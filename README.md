# Replast - Plastic Recycling Rewards System 🌱♻️

Replast is a blockchain-based incentive system built on Clarity smart contracts that rewards users with tokens for depositing plastic waste for recycling. The system encourages environmental responsibility by providing tangible rewards for sustainable behavior.

## System Overview

### Core Features
- **Token Rewards**: Users earn REPLAST tokens for each plastic deposit
- **Deposit Tracking**: Comprehensive tracking of all plastic deposits by type and weight
- **Reward Calculation**: Dynamic reward calculation based on plastic type and deposit weight
- **User Management**: User registration and profile management system
- **Environmental Impact**: Track total plastic collected and environmental benefits

### Smart Contracts

#### 1. Plastic Rewards Contract (`plastic-rewards.clar`)
The main contract handling the core functionality:
- User registration and profile management
- Plastic deposit recording and validation
- Token reward calculation and distribution
- Environmental impact tracking
- Administrative functions for system management

#### 2. Replast Token Contract (`replast-token.clar`)
A fungible token contract for the REPLAST reward token:
- Standard fungible token implementation
- Mint/burn functionality for rewards
- Transfer capabilities
- Balance tracking and supply management

## Token Economy

### Reward Structure
- **PET Bottles**: 10 REPLAST per kg
- **HDPE Containers**: 8 REPLAST per kg
- **Mixed Plastics**: 5 REPLAST per kg
- **Film Plastics**: 3 REPLAST per kg

### Incentive Mechanisms
- Base rewards for all plastic types
- Bonus multipliers for consistent users
- Special campaigns and challenges
- Environmental milestone rewards

## Technical Architecture

### Contract Specifications
- Built with Clarity smart contract language
- Deployed on Stacks blockchain
- Comprehensive error handling and validation
- Gas-efficient operations
- Secure access controls

### Data Structures
- User profiles with deposit history
- Plastic type classifications
- Reward calculation algorithms
- Environmental impact metrics

## Getting Started

### Prerequisites
- Stacks wallet
- Clarinet development environment
- Node.js and npm

### Installation
1. Clone the repository
2. Install dependencies: `npm install`
3. Check contracts: `clarinet check`
4. Run tests: `npm test`

### Usage
1. Register as a user in the system
2. Deposit plastic waste at participating collection points
3. Earn REPLAST tokens automatically
4. Track your environmental impact
5. Use tokens for rewards or trade them

## Environmental Impact

The Replast system contributes to environmental sustainability by:
- Incentivizing proper plastic waste disposal
- Increasing recycling participation rates
- Providing data for environmental impact measurement
- Supporting circular economy principles

## Development

### Testing
Run the test suite with:
```bash
npm test
```

### Contract Validation
Validate contract syntax:
```bash
clarinet check
```

### Deployment
Deploy to testnet or mainnet using Clarinet deployment tools.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Submit a pull request

## License

MIT License - see LICENSE file for details.

## Contact

For questions or support, please open an issue in the repository.

---

*Replast - Making recycling rewarding, one plastic deposit at a time.* 🌍
