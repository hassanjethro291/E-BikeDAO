# E-BikeDAO 🚴‍♂️

## Overview

E-BikeDAO is a decentralized autonomous organization (DAO) that enables shared ownership and leasing of electric bicycles. The system allows community members to collectively own e-bikes and lease them to users for specific time periods, creating a sustainable and community-driven mobility solution.

## Core Concept

The E-BikeDAO operates on the principle of fractional ownership, where multiple users can own shares in electric bicycles. These bikes can then be leased by community members or external users, generating revenue that is distributed back to the bike owners proportional to their ownership stakes.

## System Architecture

The E-BikeDAO consists of two main smart contracts:

### 1. Bike Registry Contract (`bike-registry.clar`)
- **Bike Registration**: Register new e-bikes in the system with unique identifiers
- **Ownership Management**: Track fractional ownership shares for each bike
- **Share Trading**: Allow users to buy and sell ownership shares
- **Bike Status**: Monitor bike condition, location, and availability
- **Owner Rewards**: Track and distribute earnings to bike owners

### 2. Lease Manager Contract (`lease-manager.clar`)
- **Lease Creation**: Enable users to lease bikes for specific time periods
- **Payment Processing**: Handle lease payments and security deposits
- **Lease Tracking**: Monitor active leases and rental periods
- **Return Processing**: Handle bike returns and condition checks
- **Revenue Distribution**: Distribute lease income to bike owners

## Key Features

### Shared Ownership Model
- Multiple users can own fractional shares of a single e-bike
- Ownership shares are represented as percentages (0-100)
- Owners receive proportional rewards from lease income
- Shares can be traded between users

### Flexible Leasing System
- Hourly, daily, and weekly lease options
- Dynamic pricing based on demand and bike condition
- Security deposit system to protect against damage
- Automatic lease extensions with sufficient payment

### Community Governance
- Decentralized decision-making for bike maintenance
- Community-driven pricing strategies
- Transparent revenue distribution
- Democratic bike acquisition and retirement

### Economic Incentives
- Bike owners earn passive income from leases
- Lessees access affordable e-bike transportation
- Community benefits from reduced carbon emissions
- Sustainable business model with reinvestment capabilities

## How It Works

### For Bike Owners
1. **Register a Bike**: Add an e-bike to the registry with basic information
2. **Set Ownership**: Define your ownership percentage (can be 100% or shared)
3. **Earn Rewards**: Receive proportional income from all leases
4. **Manage Assets**: Vote on maintenance, pricing, and bike lifecycle decisions

### For Lessees
1. **Browse Available Bikes**: View bikes available for lease with pricing
2. **Create Lease**: Select a bike and lease duration, pay upfront
3. **Use the Bike**: Enjoy your e-bike during the lease period
4. **Return Safely**: Return the bike in good condition to complete the lease

### For the Community
1. **Participate in Governance**: Vote on system parameters and policies
2. **Expand Fleet**: Collectively invest in new e-bikes for the network
3. **Maintain Quality**: Ensure bikes are well-maintained and accessible
4. **Share Benefits**: Enjoy a sustainable, community-owned mobility solution

## Smart Contract Functions

### Bike Registry Contract
- `register-bike`: Add a new e-bike to the system
- `transfer-shares`: Transfer ownership shares between users
- `get-bike-info`: Retrieve detailed information about a specific bike
- `get-ownership-share`: Check a user's ownership percentage in a bike
- `update-bike-status`: Update bike condition and location
- `distribute-earnings`: Distribute lease income to owners

### Lease Manager Contract
- `create-lease`: Start a new bike lease
- `extend-lease`: Extend an existing lease period
- `end-lease`: Complete a lease and process return
- `get-lease-info`: Retrieve lease details and status
- `calculate-lease-cost`: Determine lease pricing
- `process-payment`: Handle lease payments and deposits

## Revenue Model

1. **Lease Fees**: Primary income from bike rentals
2. **Security Deposits**: Protection against damage (refundable)
3. **Late Fees**: Penalties for overdue returns
4. **Membership Fees**: Optional premium features and benefits

Revenue is automatically distributed to bike owners based on their ownership percentages, minus a small protocol fee for system maintenance and development.

## Benefits

### Environmental Impact
- Reduces individual car usage
- Promotes sustainable transportation
- Lower carbon footprint through shared resources
- Encourages active mobility

### Economic Benefits
- Affordable access to e-bikes without full ownership
- Passive income opportunities for bike owners
- Community wealth building through shared assets
- Lower transportation costs for users

### Social Impact
- Builds community connections through shared ownership
- Democratizes access to premium transportation
- Creates local economic opportunities
- Fosters environmental responsibility

## Getting Started

### Prerequisites
- Clarinet development environment
- Basic understanding of Clarity smart contracts
- STX tokens for testing and deployment

### Installation
```bash
git clone <repository-url>
cd E-BikeDAO
clarinet check
clarinet test
```

### Testing
Run the comprehensive test suite to ensure all functions work correctly:
```bash
clarinet test
```

### Deployment
Deploy to testnet or mainnet using Clarinet:
```bash
clarinet deploy --testnet
```

## Future Enhancements

- Mobile app integration for seamless bike access
- IoT connectivity for real-time bike monitoring
- Insurance integration for comprehensive coverage
- Cross-city network expansion
- Integration with other DeFi protocols
- Carbon credit generation and trading

## Contributing

We welcome contributions from the community! Please see our contributing guidelines for more information on how to get involved in developing the E-BikeDAO ecosystem.

## License

This project is licensed under the MIT License - see the LICENSE file for details.

---

**Join the E-BikeDAO community and help build the future of sustainable, decentralized transportation!** 🌍🚴‍♂️