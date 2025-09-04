// SPDX-License-Identifier: GPL-3.0

pragma solidity ^0.8.20;

/**
 * @title Admin
 * @author Alisha M. Rajan
 * @author Sindric Solutions
 *
 */

contract Admin {

    //////////////////////
    // Events           //
    //////////////////////

    /**
    * event emitted when an admin account is added
    * @param account - The address of the account that is given admin access.
    */
    event AdminAdded(address account);

    /**
    * event emitted when an admin account is removed
    * @param account - The address of the account that is revoked admin access.
    */
    event AdminRemoved(address account);

    ////////////////////////
    // State Variables    //
    ////////////////////////
    mapping(address => bool) public s_IsAdmin;

    address public immutable s_SuperAdmin;

    ////////////////////////
    // Errors             //
    ////////////////////////
    /**
     * Error case when a function is being called by an account which is not an Admin.
     */
    error OnlyAdminAllowed__AccessDenied();

    /**
     * Error case when a function is being called by an account which is not the Super Admin.
     */
    error OnlySuperAdminAllowed__AccessDenied();

     /**
    * Error case when a function is called with the account as a zero address.
    */
    error ZeroAddress__CheckAccountAddress();

    //////////////////////
    // Modifiers        //
    //////////////////////
    modifier onlyAdmin() {
        if(!s_IsAdmin[msg.sender]){
            revert  OnlyAdminAllowed__AccessDenied();
        }
        _;
    }

    modifier onlySuperAdmin() {
        if(msg.sender != s_SuperAdmin){
            revert  OnlySuperAdminAllowed__AccessDenied();
        }
        _;
    }

    modifier onlyNonZeroAddress(address account) {
        if(account == address(0)){
            revert ZeroAddress__CheckAccountAddress();
        }
        _;
    }

    /**
    * @notice Grants an account admin access
    * @param account - The address of the new admin account
    */
    function setAdmin(address account) external virtual onlySuperAdmin onlyNonZeroAddress(account){
        s_IsAdmin[account] = true;

        emit  AdminAdded(account);
    }

    /**
    * @notice Revokes an account's admin access
    * @param account - The address of the admin account
    */
    function removeAdmin(address account) external virtual onlySuperAdmin onlyNonZeroAddress(account){
        s_IsAdmin[account] = false;

        emit  AdminRemoved(account);
    }
}

