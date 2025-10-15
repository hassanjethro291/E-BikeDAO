;; E-BikeDAO Lease Manager Contract
;; Handles bike leasing, payments, and rental periods

;; Constants
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-BIKE-NOT-FOUND (err u201))
(define-constant ERR-BIKE-NOT-AVAILABLE (err u202))
(define-constant ERR-LEASE-NOT-FOUND (err u203))
(define-constant ERR-LEASE-ALREADY-ACTIVE (err u204))
(define-constant ERR-LEASE-EXPIRED (err u205))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u206))
(define-constant ERR-INVALID-DURATION (err u207))
(define-constant ERR-LEASE-ALREADY-ENDED (err u208))
(define-constant ERR-TRANSFER-FAILED (err u209))
(define-constant ERR-INVALID-RETURN-CONDITION (err u210))

;; Data Variables
(define-data-var next-lease-id uint u1)
(define-data-var contract-owner principal tx-sender)
(define-data-var security-deposit-rate uint u20) ;; 20% of daily rate
(define-data-var late-fee-rate uint u10) ;; 10% of daily rate per day

;; Lease duration types
(define-constant DURATION-HOURLY u1)
(define-constant DURATION-DAILY u2)
(define-constant DURATION-WEEKLY u3)

;; Lease status constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-COMPLETED u2)
(define-constant STATUS-OVERDUE u3)
(define-constant STATUS-CANCELLED u4)

;; Data Maps

;; Main lease registry
(define-map leases
    { lease-id: uint }
    {
        bike-id: uint,
        lessee: principal,
        start-time: uint,
        end-time: uint,
        duration-type: uint, ;; hourly, daily, weekly
        duration-amount: uint,
        hourly-rate: uint,
        daily-rate: uint,
        total-cost: uint,
        security-deposit: uint,
        deposit-paid: uint,
        status: uint,
        return-condition: uint, ;; 1-10 scale when returned
        created-at: uint
    }
)

;; Active lease tracking by bike
(define-map active-leases
    { bike-id: uint }
    { lease-id: uint, lessee: principal }
)

;; User lease history
(define-map user-lease-count
    { user: principal }
    { total-leases: uint, active-leases: uint }
)

;; Payment tracking
(define-map lease-payments
    { lease-id: uint }
    {
        base-payment: uint,
        security-deposit: uint,
        late-fees: uint,
        total-paid: uint,
        deposit-returned: uint
    }
)

;; Public Functions

;; Create a new lease
(define-public (create-lease
    (bike-id uint)
    (duration-type uint)
    (duration-amount uint)
)
    (let 
        (
            (lease-id (var-get next-lease-id))
            (caller tx-sender)
            ;; Get bike info from bike-registry contract
            (bike-info (unwrap! (contract-call? .bike-registry get-bike-info bike-id) ERR-BIKE-NOT-FOUND))
            (is-available (contract-call? .bike-registry is-bike-available bike-id))
            (hourly-rate (get hourly-rate bike-info))
            (daily-rate (get daily-rate bike-info))
            (current-time stacks-block-height)
        )
        ;; Validate inputs
        (asserts! is-available ERR-BIKE-NOT-AVAILABLE)
        (asserts! (> duration-amount u0) ERR-INVALID-DURATION)
        (asserts! 
            (or 
                (is-eq duration-type DURATION-HOURLY)
                (is-eq duration-type DURATION-DAILY)
                (is-eq duration-type DURATION-WEEKLY)
            )
            ERR-INVALID-DURATION
        )
        
        ;; Check if bike already has active lease
        (asserts! (is-none (map-get? active-leases { bike-id: bike-id })) ERR-LEASE-ALREADY-ACTIVE)
        
        ;; Calculate lease cost and duration
        (let 
            (
                (total-cost (calculate-total-cost duration-type duration-amount hourly-rate daily-rate))
                (security-deposit (/ (* daily-rate (var-get security-deposit-rate)) u100))
                (end-time (+ current-time (calculate-lease-blocks duration-type duration-amount)))
            )
            
            ;; Create lease record
            (map-set leases
                { lease-id: lease-id }
                {
                    bike-id: bike-id,
                    lessee: caller,
                    start-time: current-time,
                    end-time: end-time,
                    duration-type: duration-type,
                    duration-amount: duration-amount,
                    hourly-rate: hourly-rate,
                    daily-rate: daily-rate,
                    total-cost: total-cost,
                    security-deposit: security-deposit,
                    deposit-paid: u0,
                    status: STATUS-ACTIVE,
                    return-condition: u0,
                    created-at: current-time
                }
            )
            
            ;; Mark bike as leased in bike registry
            (try! (contract-call? .bike-registry update-bike-status bike-id u2))
            
            ;; Track active lease
            (map-set active-leases
                { bike-id: bike-id }
                { lease-id: lease-id, lessee: caller }
            )
            
            ;; Initialize payment tracking
            (map-set lease-payments
                { lease-id: lease-id }
                {
                    base-payment: u0,
                    security-deposit: u0,
                    late-fees: u0,
                    total-paid: u0,
                    deposit-returned: u0
                }
            )
            
            ;; Update user lease count
            (let 
                (
                    (user-stats (default-to { total-leases: u0, active-leases: u0 } 
                        (map-get? user-lease-count { user: caller })))
                )
                (map-set user-lease-count
                    { user: caller }
                    {
                        total-leases: (+ (get total-leases user-stats) u1),
                        active-leases: (+ (get active-leases user-stats) u1)
                    }
                )
            )
            
            ;; Increment next lease ID
            (var-set next-lease-id (+ lease-id u1))
            
            (ok { lease-id: lease-id, total-cost: total-cost, security-deposit: security-deposit })
        )
    )
)

;; Process lease payment
(define-public (process-payment (lease-id uint) (payment-amount uint))
    (let 
        (
            (lease (unwrap! (map-get? leases { lease-id: lease-id }) ERR-LEASE-NOT-FOUND))
            (caller tx-sender)
            (payments (default-to 
                { base-payment: u0, security-deposit: u0, late-fees: u0, total-paid: u0, deposit-returned: u0 }
                (map-get? lease-payments { lease-id: lease-id })))
        )
        ;; Verify caller is the lessee
        (asserts! (is-eq caller (get lessee lease)) ERR-NOT-AUTHORIZED)
        
        ;; Verify payment amount
        (asserts! (> payment-amount u0) ERR-INSUFFICIENT-PAYMENT)
        
        ;; Update payment tracking
        (map-set lease-payments
            { lease-id: lease-id }
            (merge payments { total-paid: (+ (get total-paid payments) payment-amount) })
        )
        
        (ok true)
    )
)

;; End lease and return bike
(define-public (end-lease (lease-id uint) (return-condition uint))
    (let 
        (
            (lease (unwrap! (map-get? leases { lease-id: lease-id }) ERR-LEASE-NOT-FOUND))
            (caller tx-sender)
            (bike-id (get bike-id lease))
            (current-time stacks-block-height)
        )
        ;; Verify caller is the lessee or bike owner
        (asserts! 
            (or 
                (is-eq caller (get lessee lease))
                (> (contract-call? .bike-registry get-ownership-share bike-id caller) u0)
            )
            ERR-NOT-AUTHORIZED
        )
        
        ;; Verify lease is still active
        (asserts! (is-eq (get status lease) STATUS-ACTIVE) ERR-LEASE-ALREADY-ENDED)
        
        ;; Validate return condition
        (asserts! (and (> return-condition u0) (<= return-condition u10)) ERR-INVALID-RETURN-CONDITION)
        
        ;; Update lease status
        (let 
            (
                (final-status (if (<= current-time (get end-time lease)) STATUS-COMPLETED STATUS-OVERDUE))
                (late-fees (if (> current-time (get end-time lease))
                    (calculate-late-fees lease-id (- current-time (get end-time lease)))
                    u0))
            )
            
            ;; Update lease record
            (map-set leases
                { lease-id: lease-id }
                (merge lease { 
                    status: final-status,
                    return-condition: return-condition
                })
            )
            
            ;; Add earnings to bike registry
            (try! (contract-call? .bike-registry add-bike-earnings bike-id (get total-cost lease)))
            
            ;; Mark bike as available in bike registry
            (try! (contract-call? .bike-registry update-bike-status bike-id u1))
            
            ;; Remove from active leases
            (map-delete active-leases { bike-id: bike-id })
            
            ;; Update user lease count
            (let 
                (
                    (user-stats (default-to { total-leases: u0, active-leases: u0 } 
                        (map-get? user-lease-count { user: (get lessee lease) })))
                )
                (map-set user-lease-count
                    { user: (get lessee lease) }
                    {
                        total-leases: (get total-leases user-stats),
                        active-leases: (- (get active-leases user-stats) u1)
                    }
                )
            )
            
            (ok { status: final-status, late-fees: late-fees })
        )
    )
)

;; Extend lease duration
(define-public (extend-lease (lease-id uint) (additional-duration uint))
    (let 
        (
            (lease (unwrap! (map-get? leases { lease-id: lease-id }) ERR-LEASE-NOT-FOUND))
            (caller tx-sender)
        )
        ;; Verify caller is the lessee
        (asserts! (is-eq caller (get lessee lease)) ERR-NOT-AUTHORIZED)
        
        ;; Verify lease is active
        (asserts! (is-eq (get status lease) STATUS-ACTIVE) ERR-LEASE-ALREADY-ENDED)
        
        ;; Calculate additional cost and new end time
        (let 
            (
                (additional-blocks (calculate-lease-blocks (get duration-type lease) additional-duration))
                (additional-cost (calculate-total-cost 
                    (get duration-type lease) 
                    additional-duration 
                    (get hourly-rate lease) 
                    (get daily-rate lease)))
                (new-end-time (+ (get end-time lease) additional-blocks))
            )
            
            ;; Update lease record
            (map-set leases
                { lease-id: lease-id }
                (merge lease { 
                    end-time: new-end-time,
                    duration-amount: (+ (get duration-amount lease) additional-duration),
                    total-cost: (+ (get total-cost lease) additional-cost)
                })
            )
            
            (ok { additional-cost: additional-cost, new-end-time: new-end-time })
        )
    )
)

;; Private helper functions

;; Calculate total lease cost based on duration type
(define-private (calculate-total-cost (duration-type uint) (duration-amount uint) (hourly-rate uint) (daily-rate uint))
    (if (is-eq duration-type DURATION-HOURLY)
        (* hourly-rate duration-amount)
        (if (is-eq duration-type DURATION-DAILY)
            (* daily-rate duration-amount)
            (* daily-rate (* duration-amount u7)) ;; weekly = 7 days
        )
    )
)

;; Calculate lease duration in blocks
(define-private (calculate-lease-blocks (duration-type uint) (duration-amount uint))
    (if (is-eq duration-type DURATION-HOURLY)
        (* duration-amount u10) ;; ~10 blocks per hour (6 min blocks)
        (if (is-eq duration-type DURATION-DAILY)
            (* duration-amount u144) ;; ~144 blocks per day
            (* duration-amount u1008) ;; ~1008 blocks per week
        )
    )
)

;; Calculate late fees
(define-private (calculate-late-fees (lease-id uint) (overdue-blocks uint))
    (match (map-get? leases { lease-id: lease-id })
        lease 
        (let 
            (
                (overdue-days (/ overdue-blocks u144)) ;; Convert blocks to days
                (daily-rate (get daily-rate lease))
                (late-fee-per-day (/ (* daily-rate (var-get late-fee-rate)) u100))
            )
            (* late-fee-per-day overdue-days)
        )
        u0
    )
)

;; Read-only Functions

;; Get lease information
(define-read-only (get-lease-info (lease-id uint))
    (map-get? leases { lease-id: lease-id })
)

;; Get active lease for a bike
(define-read-only (get-active-lease-for-bike (bike-id uint))
    (map-get? active-leases { bike-id: bike-id })
)

;; Get user lease statistics
(define-read-only (get-user-lease-stats (user principal))
    (map-get? user-lease-count { user: user })
)

;; Get lease payment information
(define-read-only (get-lease-payments (lease-id uint))
    (map-get? lease-payments { lease-id: lease-id })
)

;; Get next lease ID
(define-read-only (get-next-lease-id)
    (var-get next-lease-id)
)

;; Check if lease is overdue
(define-read-only (is-lease-overdue (lease-id uint))
    (match (map-get? leases { lease-id: lease-id })
        lease 
        (and 
            (is-eq (get status lease) STATUS-ACTIVE)
            (> stacks-block-height (get end-time lease))
        )
        false
    )
)

;; Get security deposit rate
(define-read-only (get-security-deposit-rate)
    (var-get security-deposit-rate)
)

;; Get late fee rate
(define-read-only (get-late-fee-rate)
    (var-get late-fee-rate)
)

;; title: lease-manager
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

