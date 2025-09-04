// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.20;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Admin} from "./Admin.sol";
import {XrpGovernance} from "./XrpGovernance.sol";

/**
* @title ProposalGovernorUpgradeable
* @author Alisha M. Rajan
* @author Sindric Solutions
*
* Governance contract for a single proposal, implemented as a UUPS proxy.
* Each instance represents one proposal, initialized with proposal details.
*/
contract XaoDaoProposal is
   Initializable,
   UUPSUpgradeable,
   Admin
{
   ////////////////////////
   // Structs            //
   ////////////////////////

   struct ProposalDetails {
       address proposer;
       string category;
       string title;
       string proposalID;
       string uri;
       uint startTime;
       uint endTime;
   }

   struct VotingDetails {
       uint256 forVotes;
       uint256 againstVotes;
       uint256 abstainVotes;
   }

   enum VoteType {
       For,  // 0
       Against, // 1
       Abstain //2
   }

   ////////////////////////
   // Errors             //
   ////////////////////////

   //////////////////////
   // Errors           //
   //////////////////////
   /**
    * @notice Thrown when a zero address is provided for the governance token
    */
   error ZeroAddress__CheckTokenAddress();

   /**
    * @notice Thrown when a zero address is provided for the router contract
    */
   error ZeroAddress__CheckRouterAddress();

   /**
    * @notice Thrown when a zero address is provided for the proposer
    */
   error ZeroAddress__CheckProposerAddress();

   /**
   * @notice Thrown when a zero address is provided for the voter
   */
   error ZeroAddress__CheckVoterAddress();

   /**
   * @notice Thrown when the quorum is not reached before execute
    */
   error QuorumNotReached__CheckQuorumVotes();

   /**
   * @notice Thrown when the proposal details are invalid
   */
   error InvalidProposal__CheckProposalDetails();

   /**
    * @notice Thrown when the proposal has already been executed
    */
   error ProposalAlreadyExecuted__CannotExecute();

   /**
    * @notice Thrown when the proposal has not ended yet
    */
   error ProposalNotEnded__CannotExecute();

   /**
   * @notice Thrown when the winning vote has already been set
    */
   error WinningVoteAlreadySet__CannotExecute();

   /**
   * @notice Thrown when an onlyRouter function is called by an address which is not set as the router
   */
   error OnlyRouterAllowed__AccessDenied();

   /**
   * @notice Thrown when a user tries to vote but the voting has not started yet
   */
   error VotingNotStarted__CannotVote();

   /**
   * @notice Thrown when a user tries to vote but the voting has already ended
   */
   error VotingEnded__CannotVote();

   /**
   * @notice Thrown when a user tries to vote but has already voted
   */
   error UserAlreadyVoted__CannotVote();

   /**
   * @notice Thrown when a user tries to vote with a weight greater than the assigned tokenWeight for the proposal
   */
   error VoteLimitExceeded__CannotVote();

   /**
   * @notice Thrown when someone tries to view votes before the proposal has ended
    */
   error ProposalNotEnded__CannotViewVotes();

   ////////////////////////
   // Events             //
   ////////////////////////

   /**
   * @notice Emitted when a proposal is initialized
   */
   event ProposalInitialized(string indexed proposalId, ProposalDetails details, address proposer, uint startTime);

   /**
   * @notice Emitted when a proposal is executed
   */
   event ProposalExecuted(string indexed proposalId, VoteType winningVote);

   /**
   * @notice Emitted when a vote is casted by a voter
   */
   event VoteCast(address indexed voter, string proposalId, VoteType vote, uint256 weight);

   ////////////////////////
   // State Variables    //
   ////////////////////////

   ProposalDetails public s_Proposal;
   VotingDetails private s_VotingDetails;

   uint256 public s_Quorum;
   uint256 public s_TotalCurrentVotes;

   VoteType public s_WinningVote;
   bool public s_WinningVoteSet;

   address public s_GovernanceToken;
   address public s_Router;

   mapping(address => uint256) public s_UserVoteCount;
   mapping(address => bool) public s_HasUserVoted;

   string public s_Category;
   string public s_Title;
   string public s_ProposalID;
   string public s_Uri;

   bool public s_Executed;


   //////////////////////
   // Functions        //
   //////////////////////

   constructor() {
   }

   ///////////////////
   // Modifiers     //
   ///////////////////

   /**
    * @notice Check to ensure the function is being called via the router contract.
    */
   modifier onlyRouter() {
       if (msg.sender != s_Router) {
           revert OnlyRouterAllowed__AccessDenied();
       }
       _;
   }

   /////////////////////////////////////////
   // Public Functions                    //
   /////////////////////////////////////////

   /**
    * @notice Initializes the contract with proposal and governance details
    * @param token - Address of the IVotes-compatible governance token (e.g., VotingToken)
    * @param router - Address of the router contract
    * @param quorumNeeded -
    * @param details - The details for the proposal
    */
   function initialize(
       address token,
       address router,
       uint256 quorumNeeded,
       ProposalDetails memory details
   ) public initializer {
       _initialize(token, router, quorumNeeded, details);
   }

   /**
    * @notice Internal function to initialize the contract
    */
   function _initialize(
       address token,
       address router,
       uint256 quorumNeeded,
       ProposalDetails memory details
   ) internal {
       _beforeInitialize(token, router, details.proposer, details.proposalID);

       __UUPSUpgradeable_init();
       s_IsAdmin[msg.sender] = true;
 
       s_GovernanceToken = token;
       s_Router = router;

       s_Proposal = ProposalDetails({
           proposer: details.proposer,
           category: details.category,
           title: details.title,
           proposalID: details.proposalID,
           uri: details.uri,
           startTime: details.startTime,
           endTime: details.endTime
       });

       s_Category =  details.category;
       s_Title =  details.title;
       s_ProposalID =  details.proposalID;
       s_Uri =  details.uri;
     
       s_Quorum = quorumNeeded;

       emit ProposalInitialized(details.proposalID, details, details.proposer, s_Proposal.startTime);
   }

   /**
    * @notice Casts a vote on the proposal
    * @param vote Vote type (0 = For, 1 = Against, 2 = Abstain)
    */
   function castVote(address user, VoteType vote, uint256 weight) public onlyRouter returns (bool) {
       _beforeVote(user, weight); //check proposal initialized, check user address correct, proposal not closed, check weight is equal to token weight mapping in governance contract

       s_UserVoteCount[user] += weight;
       s_HasUserVoted[user] = true;
     
       s_TotalCurrentVotes += weight;

       if(vote == VoteType.For){
           s_VotingDetails.forVotes += weight;
       } else if (vote == VoteType.Against){
           s_VotingDetails.againstVotes += weight;
       } else {
           s_VotingDetails.abstainVotes += weight;
       }

       emit VoteCast(user, s_ProposalID, vote, weight);
       return true;
   }

   /**
    * @notice Executes the proposal
    // check for quorum votes are satisfies
    */
   function execute(VoteType winningVote) public payable onlyRouter returns (bool) {
       _beforeExecute(); //check proposal ended, quorum reached, winning vote not already set

       s_WinningVote = winningVote;
       s_WinningVoteSet = true;
       s_Executed = true;

       emit ProposalExecuted(s_ProposalID, winningVote);
       return true;
   }

   /**
    * @notice Authorizes contract upgrades
    */
   function _authorizeUpgrade(address newImplementation) internal override onlyAdmin {}

   /////////////////////////////////////////
   // Public View Functions               //
   /////////////////////////////////////////

   /**
    * @notice Returns proposal details
    */
   function viewProposalDetails() public view returns (ProposalDetails memory proposalDetails) {
       proposalDetails = s_Proposal;
       return (proposalDetails);
   }

   /**
   * @notice Returns voting details of the proposal if proposal has ended
   */
   function viewVotingDetails() public view returns (VotingDetails memory votingDetails){
       _beforeViewVotingDetails(); // check proposal ended

       return s_VotingDetails;
   }

   /**
   * @notice Returns voting details of the proposal for the admin before proposal ends
   */
   function viewVotingDetailsAdmin() public view onlyRouter returns (VotingDetails memory votingDetails){
       return s_VotingDetails;
   }

   /**
    * @notice Returns the quorum needed for the proposal
    */
   function viewQuorum() public view returns (uint256) {
       return s_Quorum;
   }

   /**
   * @notice Returns the total current votes of the proposal
   */
   function viewTotalCurrentVotes() public view returns(uint256) {
       return s_TotalCurrentVotes;
   }


   /**
    * @notice Returns the voting period
    */
   function viewVotingPeriod() public view returns (uint256) {
       ProposalDetails memory proposal = s_Proposal;
       return proposal.endTime - proposal.startTime;
   }

   /**
    * @notice Returns if a user has voted and the user's votes for the proposal
    */
   function viewUserVotes(address user) public view returns (bool hasVoted, uint256 votes) {
       return (s_HasUserVoted[user], s_UserVoteCount[user]);
   }

   /**
    * @notice Checks if the proposal has reached quorum
    */
   function viewQuorumReached() public view returns (bool) {
       uint256 totalVotes = s_TotalCurrentVotes;
       return totalVotes > s_Quorum;
   }

   /**
    * @notice Returns winningVote set and winningVote
    */
   function viewWinningVote() public view returns (bool winningVoteSet, VoteType winningVote) {
       return(s_WinningVoteSet, s_WinningVote);
   }


   ///////////////
   // Hooks     //
   ///////////////

   function _beforeInitialize(
       address token,
       address router,
       address proposer,
       string memory proposalId
   ) public pure{
       if (token == address(0)) {
           revert ZeroAddress__CheckTokenAddress();
       }
       if (router == address(0)) {
           revert ZeroAddress__CheckRouterAddress();
       }
       if (proposer == address(0)){
           revert ZeroAddress__CheckProposerAddress();
       }
       if (bytes(proposalId).length == 0) {
           revert InvalidProposal__CheckProposalDetails();
       }
   }

   function _beforeVote(
       address user,
       uint256 weight
   ) public view {
       //check proposal initialized, check user address correct, proposal not closed, check weight is less or equal to token balance

       uint256 tokenWeight = XrpGovernance(s_GovernanceToken).getProposalWeight(user, s_Proposal.proposalID);

       if (block.timestamp < s_Proposal.startTime) {
           revert VotingNotStarted__CannotVote();
       }
       if (block.timestamp > s_Proposal.endTime) {
           revert VotingEnded__CannotVote();
       }
       if (user == address(0)){
           revert ZeroAddress__CheckVoterAddress();
       }
       if (s_HasUserVoted[user] == true){
           revert UserAlreadyVoted__CannotVote();
       }
       if (weight != tokenWeight) {
           revert VoteLimitExceeded__CannotVote();
       }
   }

   function _beforeExecute(
       ) public view {
       //check proposal ended, quorum reached, winning vote not already set
       uint256 totalVotes = s_VotingDetails.forVotes + s_VotingDetails.abstainVotes + s_VotingDetails.againstVotes;

       if (block.timestamp < s_Proposal.endTime) {
            revert ProposalNotEnded__CannotExecute();
       }
       if (s_Quorum > totalVotes) {
           revert QuorumNotReached__CheckQuorumVotes();
       }
       if (s_Executed) {
           revert ProposalAlreadyExecuted__CannotExecute();
       }
       if(s_WinningVoteSet){
           revert WinningVoteAlreadySet__CannotExecute();
       }
   }

   function _beforeViewVotingDetails() public view {
       if(block.timestamp < s_Proposal.endTime){
           revert ProposalNotEnded__CannotViewVotes();
       }
   }
}


