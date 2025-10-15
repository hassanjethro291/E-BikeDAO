;; E-BikeDAO Bike Registry Contract
;; Manages bike registration, ownership shares, and bike data

;; Constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-BIKE-NOT-FOUND (err u101))
(define-constant ERR-INVALID-OWNERSHIP-SHARE (err u102))
(define-constant ERR-INSUFFICIENT-SHARES (err u103))
(define-constant ERR-BIKE-ALREADY-EXISTS (err u104))
(define-constant ERR-INVALID-BIKE-STATUS (err u105))
(define-constant ERR-CANNOT-TRANSFER-TO-SELF (err u106))
(define-constant ERR-INVALID-AMOUNT (err u107))

;; Data Variables
(define-data-var next-bike-id uint u1)
(define-data-var contract-owner principal tx-sender)
(define-data-var protocol-fee-rate uint u5) ;; 5% protocol fee

;; Bike status constants
(define-constant STATUS-AVAILABLE u1)
(define-constant STATUS-LEASED u2)
(define-constant STATUS-MAINTENANCE u3)
(define-constant STATUS-RETIRED u4)

;; Data Maps

;; Main bike registry - stores basic bike information
(define-map bikes 
    { bike-id: uint }
    {
        owner: principal,
        model: (string-ascii 50),
        year: uint,
        condition: uint, ;; 1-10 scale, 10 being new
        status: uint, ;; available, leased, maintenance, retired
        location: (string-ascii 100),
        hourly-rate: uint, ;; in micro-STX
        daily-rate: uint,  ;; in micro-STX
        total-earnings: uint,
        created-at: uint
    }
)

;; Ownership shares - tracks fractional ownership
(define-map ownership-shares
    { bike-id: uint, owner: principal }
    { share-percentage: uint } ;; 0-100
)

;; Bike earnings tracking
(define-map bike-earnings
    { bike-id: uint }
    { total-earned: uint, pending-distribution: uint }
)

;; Owner earnings tracking
(define-map owner-earnings
    { bike-id: uint, owner: principal }
    { total-earned: uint, last-withdrawal: uint }
)

;; Public Functions

;; Register a new bike in the system
(define-public (register-bike 
    (model (string-ascii 50))
    (year uint)
    (condition uint)
    (location (string-ascii 100))
    (hourly-rate uint)
    (daily-rate uint)
)
    (let 
        (
            (bike-id (var-get next-bike-id))
            (caller tx-sender)
        )
        ;; Validate inputs
        (asserts! (and (> condition u0) (<= condition u10)) ERR-INVALID-BIKE-STATUS)
        (asserts! (> hourly-rate u0) ERR-INVALID-AMOUNT)
        (asserts! (> daily-rate u0) ERR-INVALID-AMOUNT)
        
        ;; Create bike record
        (map-set bikes
            { bike-id: bike-id }
            {
                owner: caller,
                model: model,
                year: year,
                condition: condition,
                status: STATUS-AVAILABLE,
                location: location,
                hourly-rate: hourly-rate,
                daily-rate: daily-rate,
                total-earnings: u0,
                created-at: stacks-block-height
            }
        )
        
        ;; Set full ownership to registering user
        (map-set ownership-shares
            { bike-id: bike-id, owner: caller }
            { share-percentage: u100 }
        )
        
        ;; Initialize earnings tracking
        (map-set bike-earnings
            { bike-id: bike-id }
            { total-earned: u0, pending-distribution: u0 }
        )
        
        ;; Initialize owner earnings
        (map-set owner-earnings
            { bike-id: bike-id, owner: caller }
            { total-earned: u0, last-withdrawal: u0 }
        )
        
        ;; Increment next bike ID
        (var-set next-bike-id (+ bike-id u1))
        
        (ok bike-id)
    )
)

;; Transfer ownership shares between users
(define-public (transfer-shares
    (bike-id uint)
    (to principal)
    (share-amount uint)
)
    (let 
        (
            (caller tx-sender)
            (current-share (default-to u0 (get share-percentage (map-get? ownership-shares { bike-id: bike-id, owner: caller }))))
            (recipient-share (default-to u0 (get share-percentage (map-get? ownership-shares { bike-id: bike-id, owner: to }))))
        )
        ;; Validate inputs
        (asserts! (not (is-eq caller to)) ERR-CANNOT-TRANSFER-TO-SELF)
        (asserts! (> share-amount u0) ERR-INVALID-OWNERSHIP-SHARE)
        (asserts! (<= share-amount u100) ERR-INVALID-OWNERSHIP-SHARE)
        (asserts! (>= current-share share-amount) ERR-INSUFFICIENT-SHARES)
        (asserts! (is-some (map-get? bikes { bike-id: bike-id })) ERR-BIKE-NOT-FOUND)
        
        ;; Update sender's shares
        (if (is-eq current-share share-amount)
            (map-delete ownership-shares { bike-id: bike-id, owner: caller })
            (map-set ownership-shares
                { bike-id: bike-id, owner: caller }
                { share-percentage: (- current-share share-amount) }
            )
        )
        
        ;; Update recipient's shares
        (map-set ownership-shares
            { bike-id: bike-id, owner: to }
            { share-percentage: (+ recipient-share share-amount) }
        )
        
        ;; Initialize earnings for new owner if needed
        (if (is-eq recipient-share u0)
            (map-set owner-earnings
                { bike-id: bike-id, owner: to }
                { total-earned: u0, last-withdrawal: u0 }
            )
            true
        )
        
        (ok true)
    )
)

;; Update bike status (owner only)
(define-public (update-bike-status (bike-id uint) (new-status uint))
    (let 
        (
            (bike (unwrap! (map-get? bikes { bike-id: bike-id }) ERR-BIKE-NOT-FOUND))
            (caller tx-sender)
        )
        ;; Check if caller is the main owner or has significant shares
        (asserts! 
            (or 
                (is-eq caller (get owner bike))
                (>= (default-to u0 (get share-percentage (map-get? ownership-shares { bike-id: bike-id, owner: caller }))) u25)
            ) 
            ERR-NOT-AUTHORIZED
        )
        
        ;; Validate status
        (asserts! 
            (or 
                (is-eq new-status STATUS-AVAILABLE)
                (is-eq new-status STATUS-LEASED)
                (is-eq new-status STATUS-MAINTENANCE)
                (is-eq new-status STATUS-RETIRED)
            )
            ERR-INVALID-BIKE-STATUS
        )
        
        ;; Update bike status
        (map-set bikes
            { bike-id: bike-id }
            (merge bike { status: new-status })
        )
        
        (ok true)
    )
)

;; Update bike rates (owner only)
(define-public (update-bike-rates (bike-id uint) (new-hourly-rate uint) (new-daily-rate uint))
    (let 
        (
            (bike (unwrap! (map-get? bikes { bike-id: bike-id }) ERR-BIKE-NOT-FOUND))
            (caller tx-sender)
        )
        ;; Check authorization
        (asserts! 
            (or 
                (is-eq caller (get owner bike))
                (>= (default-to u0 (get share-percentage (map-get? ownership-shares { bike-id: bike-id, owner: caller }))) u25)
            ) 
            ERR-NOT-AUTHORIZED
        )
        
        ;; Validate rates
        (asserts! (> new-hourly-rate u0) ERR-INVALID-AMOUNT)
        (asserts! (> new-daily-rate u0) ERR-INVALID-AMOUNT)
        
        ;; Update rates
        (map-set bikes
            { bike-id: bike-id }
            (merge bike { 
                hourly-rate: new-hourly-rate,
                daily-rate: new-daily-rate
            })
        )
        
        (ok true)
    )
)

;; Add earnings to bike (called by lease manager contract)
(define-public (add-bike-earnings (bike-id uint) (amount uint))
    (let 
        (
            (bike (unwrap! (map-get? bikes { bike-id: bike-id }) ERR-BIKE-NOT-FOUND))
            (current-earnings (default-to { total-earned: u0, pending-distribution: u0 } 
                (map-get? bike-earnings { bike-id: bike-id })))
        )
        ;; Update bike total earnings
        (map-set bikes
            { bike-id: bike-id }
            (merge bike { total-earnings: (+ (get total-earnings bike) amount) })
        )
        
        ;; Update earnings tracking
        (map-set bike-earnings
            { bike-id: bike-id }
            {
                total-earned: (+ (get total-earned current-earnings) amount),
                pending-distribution: (+ (get pending-distribution current-earnings) amount)
            }
        )
        
        (ok true)
    )
)

;; Read-only Functions

;; Get bike information
(define-read-only (get-bike-info (bike-id uint))
    (map-get? bikes { bike-id: bike-id })
)

;; Get ownership share for a specific user and bike
(define-read-only (get-ownership-share (bike-id uint) (owner principal))
    (default-to u0 (get share-percentage (map-get? ownership-shares { bike-id: bike-id, owner: owner })))
)

;; Get bike earnings information
(define-read-only (get-bike-earnings (bike-id uint))
    (map-get? bike-earnings { bike-id: bike-id })
)

;; Get owner earnings for a specific bike
(define-read-only (get-owner-earnings (bike-id uint) (owner principal))
    (map-get? owner-earnings { bike-id: bike-id, owner: owner })
)

;; Get next bike ID
(define-read-only (get-next-bike-id)
    (var-get next-bike-id)
)

;; Get protocol fee rate
(define-read-only (get-protocol-fee-rate)
    (var-get protocol-fee-rate)
)

;; Check if bike is available for lease
(define-read-only (is-bike-available (bike-id uint))
    (match (map-get? bikes { bike-id: bike-id })
        bike (is-eq (get status bike) STATUS-AVAILABLE)
        false
    )
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (var-get contract-owner)
)

;; title: bike-registry
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

