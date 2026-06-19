// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";

/**
 * @title SubscriptionNFT
 * @dev A simple smart contract that implements subscription-based NFTs.
 * 1. Whoever deploys this contract becomes the receiver. All transaction values go to the receiver's address.
 * 2. safeMint function allows users to mint a token by sending exactly 0.5 MATIC/Ether to the receiver.
 * 3. Subscription renewal function allows renewing/extending the subscription every month by paying 0.5 MATIC.
 */
contract SubscriptionNFT is ERC721 {
    // Address of the receiver who deploys the contract and receives all payments
    address payable public immutable receiver;

    // Counter for token IDs
    uint256 private _nextTokenId;

    // Constants for pricing and duration
    uint256 public constant MINT_PRICE = 0.5 ether; // 0.5 MATIC (or ether on other EVM chains)
    uint256 public constant RENEWAL_PRICE = 0.5 ether; // 0.5 MATIC
    uint256 public constant SUBSCRIPTION_DURATION = 30 days; // 30-day billing cycle

    // Mapping from token ID to its subscription expiration timestamp
    mapping(uint256 => uint256) public subscriptionExpiresAt;

    // Events
    event SubscriptionStarted(uint256 indexed tokenId, address indexed subscriber, uint256 expiresAt);
    event SubscriptionRenewed(uint256 indexed tokenId, uint256 newExpiresAt);

    /**
     * @dev Constructor sets the receiver to the address that deploys the contract.
     */
    constructor() ERC721("Web3SubscriptionNFT", "W3SUB") {
        receiver = payable(msg.sender);
    }

    /**
     * @dev Mints a subscription NFT.
     * Requires sending exactly 0.5 MATIC.
     * The payment is forwarded directly to the receiver.
     */
    function safeMint(address to) public payable returns (uint256) {
        require(msg.value == MINT_PRICE, "Incorrect MATIC amount sent. Must be exactly 0.5 MATIC.");

        uint256 tokenId = _nextTokenId;
        _nextTokenId++;

        // Mint the token to the recipient
        _safeMint(to, tokenId);

        // Set subscription expiration to 30 days from now
        uint256 expiresAt = block.timestamp + SUBSCRIPTION_DURATION;
        subscriptionExpiresAt[tokenId] = expiresAt;

        // Forward payment directly to the receiver
        (bool success, ) = receiver.call{value: msg.value}("");
        require(success, "Transfer to receiver failed");

        emit SubscriptionStarted(tokenId, to, expiresAt);

        return tokenId;
    }

    /**
     * @dev Renews/extends the subscription of a specific token by 30 days.
     * Requires sending exactly 0.5 MATIC.
     * The payment is forwarded directly to the receiver.
     */
    function renewSubscription(uint256 tokenId) public payable {
        // Ensure the token has been minted and exists
        require(_ownerOf(tokenId) != address(0), "Token does not exist");
        require(msg.value == RENEWAL_PRICE, "Incorrect MATIC amount sent. Must be exactly 0.5 MATIC.");

        uint256 currentExpiration = subscriptionExpiresAt[tokenId];
        uint256 newExpiration;

        if (currentExpiration < block.timestamp) {
            // If the subscription has already expired, start the 30 days from the current block timestamp
            newExpiration = block.timestamp + SUBSCRIPTION_DURATION;
        } else {
            // If the subscription is still active, extend the current expiration date by 30 days
            newExpiration = currentExpiration + SUBSCRIPTION_DURATION;
        }

        subscriptionExpiresAt[tokenId] = newExpiration;

        // Forward payment directly to the receiver
        (bool success, ) = receiver.call{value: msg.value}("");
        require(success, "Transfer to receiver failed");

        emit SubscriptionRenewed(tokenId, newExpiration);
    }

    /**
     * @dev Checks if a subscription is currently active for a given token ID.
     */
    function isSubscriptionActive(uint256 tokenId) public view returns (bool) {
        require(_ownerOf(tokenId) != address(0), "Token does not exist");
        return block.timestamp <= subscriptionExpiresAt[tokenId];
    }

    /**
     * @dev Returns the remaining time in seconds for a subscription. Returns 0 if expired.
     */
    function subscriptionRemainingTime(uint256 tokenId) public view returns (uint256) {
        require(_ownerOf(tokenId) != address(0), "Token does not exist");
        uint256 expiration = subscriptionExpiresAt[tokenId];
        if (block.timestamp >= expiration) {
            return 0;
        }
        return expiration - block.timestamp;
    }

    /**
     * @dev Fallback function to handle direct MATIC transfers to the contract, 
     * forwarding them immediately to the receiver.
     */
    receive() external payable {
        (bool success, ) = receiver.call{value: msg.value}("");
        require(success, "Transfer to receiver failed");
    }
}
