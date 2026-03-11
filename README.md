# Gym Membership SaaS

A blockchain-based gym membership platform built on Stacks using Clarity smart contracts. This platform captures the essence of modern gym memberships - subscriptions you pay for monthly but actually use twice a year.

## Overview

This decentralized application implements a realistic gym membership system with smart contracts that handle:

- **January Resolution Traffic Spike**: Manages massive membership loads that traditionally disappear by February
- **Guilt-Based Billing**: Implements dynamic pricing that charges more the less members use their membership
- **Tomorrow Promise Retry**: A scheduling system that keeps rescheduling workout tasks members swore they'd start today

## Features

### January Resolution Traffic Spike Contract
- Handles high-volume membership registrations during peak seasons
- Automatically scales pricing based on demand
- Tracks member activity patterns throughout the year
- Implements cooldown periods for inactive members

### Guilt-Based Billing Contract
- Dynamic pricing mechanism based on actual gym usage
- Higher fees for less active members
- Transparent billing calculations on-chain
- Grace period system for member retention
- Automatic fee adjustments based on check-in frequency

## Architecture

The system consists of two independent smart contracts:

1. **january-resolution-traffic-spike.clar**: Membership registration and activity tracking
2. **guilt-based-billing.clar**: Dynamic billing and payment processing

Both contracts are designed to work independently without cross-contract calls, ensuring maximum security and simplicity.

## Smart Contract Details

### Data Structures
- **Membership Records**: Stores member information, join dates, and activity metrics
- **Billing Cycles**: Tracks payment periods and usage statistics
- **Activity Logs**: Records gym check-ins and workout sessions

### Key Functions
- Member registration and onboarding
- Gym check-in tracking
- Billing calculation and processing
- Membership status management
- Usage analytics and reporting

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for testing
- Node.js (for running tests)

### Installation

```bash
# Clone the repository
git clone https://github.com/fatimalawalshehu080-art/Gym-Membership-SaaS.git
cd Gym-Membership-SaaS

# Check contracts
clarinet check

# Run tests
npm test
```

### Testing

Run the test suite to verify contract functionality:

```bash
clarinet test
```

## Usage

### Registering a New Membership

```clarity
(contract-call? .january-resolution-traffic-spike register-member u12)
```

### Recording Gym Check-in

```clarity
(contract-call? .january-resolution-traffic-spike check-in)
```

### Processing Monthly Billing

```clarity
(contract-call? .guilt-based-billing calculate-monthly-fee)
```

## Contract Specifications

### January Resolution Traffic Spike
- Manages membership capacity: up to 10,000 concurrent members
- Dynamic pricing during peak periods (Jan-Feb)
- Automatic member status updates based on activity
- Tiered membership levels (Basic, Standard, Premium)

### Guilt-Based Billing
- Base fee: 50 STX per month
- Usage multiplier: 1.5x for <4 monthly check-ins
- Maximum fee cap: 150 STX per month
- Grace period: 30 days before status change

## Security

All contracts have been designed with security best practices:
- No cross-contract dependencies
- Input validation on all public functions
- Authorization checks for sensitive operations
- Overflow protection on arithmetic operations

## Roadmap

- [ ] Add member referral system
- [ ] Implement class booking functionality
- [ ] Create loyalty rewards program
- [ ] Add multi-gym location support
- [ ] Mobile app integration

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

MIT License - see LICENSE file for details

## Support

For questions or support, please open an issue on GitHub.

---

**Note**: This is a demonstration project showcasing Clarity smart contract development. Use at your own risk in production environments.
