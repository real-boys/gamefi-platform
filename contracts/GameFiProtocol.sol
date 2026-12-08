// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

/// @title GameFi Platform
/// @notice GameFi platform with play-to-earn rewards and staking boosts
contract GameFiProtocol is ReentrancyGuard {
    IERC20 public rewardToken;

    struct Player { uint256 level; uint256 xp; uint256 totalEarned; uint256 stakedAmount; bool registered; }
    struct GameSession { address player; uint256 score; uint256 timestamp; bool claimed; }

    mapping(address => Player) public players;
    mapping(uint256 => GameSession) public sessions;
    mapping(address => uint256[]) public playerSessions;

    uint256 public sessionCount;
    uint256 public constant BASE_REWARD = 10e18;
    uint256 public constant XP_PER_LEVEL = 1000;
    uint256 public constant STAKE_BOOST = 50;

    event PlayerRegistered(address indexed player);
    event SessionCompleted(uint256 indexed sessionId, address player, uint256 score, uint256 reward);
    event Staked(address indexed player, uint256 amount);
    event Unstaked(address indexed player, uint256 amount);

    constructor(address _rewardToken) { rewardToken = IERC20(_rewardToken); }

    function register() external {
        require(!players[msg.sender].registered, "Already registered");
        players[msg.sender] = Player(1, 0, 0, 0, true);
        emit PlayerRegistered(msg.sender);
    }

    function stake(uint256 amount) external nonReentrant {
        require(players[msg.sender].registered, "Not registered");
        rewardToken.transferFrom(msg.sender, address(this), amount);
        players[msg.sender].stakedAmount += amount;
        emit Staked(msg.sender, amount);
    }

    function unstake(uint256 amount) external nonReentrant {
        require(players[msg.sender].stakedAmount >= amount, "Insufficient stake");
        players[msg.sender].stakedAmount -= amount;
        rewardToken.transfer(msg.sender, amount);
        emit Unstaked(msg.sender, amount);
    }

    function completeSession(address player, uint256 score) external nonReentrant {
        require(players[player].registered, "Not registered");
        require(score > 0, "Zero score");
        sessionCount++;
        uint256 boost = 100 + ((players[player].stakedAmount / 1000e18) * STAKE_BOOST);
        uint256 reward = (BASE_REWARD * score * boost) / 10000;
        sessions[sessionCount] = GameSession(player, score, block.timestamp, false);
        playerSessions[player].push(sessionCount);
        players[player].xp += score;
        players[player].level = (players[player].xp / XP_PER_LEVEL) + 1;
        players[player].totalEarned += reward;
        sessions[sessionCount].claimed = true;
        rewardToken.transfer(player, reward);
        emit SessionCompleted(sessionCount, player, score, reward);
    }

    function getPlayerStats(address player) external view returns (uint256, uint256, uint256, uint256) {
        Player storage p = players[player];
        return (p.level, p.xp, p.totalEarned, p.stakedAmount);
    }
}
