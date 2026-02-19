// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract SchoolManagement {

    error NotAdmin();
    error StudentDoesNotExists(uint256 _studentId);
    error StaffDoesNotExists(uint256 _staffId);
    error LevelDoesNotExists();

    struct Student {
        uint256 id;
        string name;
        address walletAddress;
        StudentLevel levels;
        uint256 feePaid;
        bool isRegistered;
        PaymentStatus feeStatus;
        uint256 paymentTimestamp;
        uint256 registrationDate;
    }

    struct Staff{
        uint256 id;
        string name;
        address walletAddress;
        StaffRole roles;
        uint256 salary;
        PaymentStatus paymentStatus;
        bool isRegistered;
        uint256 paymentTimestamp;
        uint256   registrationDate;

    }
    enum StaffRole{
         NONE, 
         TEACHER, 
         ADMIN_STAFF, 
         ACCOUNTANT, 
         JANITOR
    }

    enum StudentLevel{
        Level100,
        Level200,
        Level300,
        Level400
    }

    enum PaymentStatus {
        UNPAID,
        PAID
    }
    /// ----- State Variable --------\\\\

    Staff[]  private S_staffArray;

    address private S_admin;
     
    uint256 private S_studentCount;
    uint256 private S_staffCount;

    mapping(StudentLevel => uint256) private S_levelFees;
    mapping(StaffRole => uint256) private S_staffSalaryByRole;
    mapping(uint256 => Student) private S_students;
    mapping(uint256 => Staff) private S_staffs;

    ///// ---- Events -------////////
    event StudentRegistered(uint256 indexed  studentId, address indexed wallet, string  name, StudentLevel level, uint256 feesPaid);
    event StaffRegistered(uint256 indexed  staffId, address indexed wallet, string  name, StaffRole role);
    event FeesPaid(uint256 indexed  studentId, uint256 amount);
    event SalaryPaid(uint256 indexed  staffId, address indexed wallet, uint256 amount);
    event LevelFeeUpdated(StudentLevel indexed level,  uint256 newFee);
    event StaffSalaryUpdated(StaffRole indexed role, uint256 newSalary);

    ///----------   Modifier ----------////

    modifier onlyAdmin () {
        if (msg.sender != S_admin){
            revert NotAdmin();
        }
        _;
    }

    modifier studentNotExists (uint256 studentId) {
        if (S_students[studentId].isRegistered == false) {
            revert StudentDoesNotExists(studentId);
        }
        _;
    }

    modifier staffNotExists (uint256 staffId) {
        if (S_staffs[staffId].isRegistered == false) {
            revert StaffDoesNotExists(staffId);
        }
        _;
    }
modifier validLevel(StudentLevel level) {
    if (uint8(level) > uint8(StudentLevel.Level400)) {
        revert LevelDoesNotExists();
    }
    _;
}
    /////// ----- Constructors -------////
    ///uint256 level100fee , uint256 level200fee, uint256 level300fee, uint256 level400fee
    constructor(){
        S_levelFees[StudentLevel.Level100] = 1 ether;
        S_levelFees[StudentLevel.Level200] = 2 ether;
        S_levelFees[StudentLevel.Level300] = 3 ether;
        S_levelFees[StudentLevel.Level400] = 4 ether;

        S_staffSalaryByRole[StaffRole.ADMIN_STAFF] = 10 ether;
        S_staffSalaryByRole[StaffRole.TEACHER] = 1 ether;

        S_admin = msg.sender;
    }
    
    function setLevelfee(StudentLevel level, uint256 fee) public onlyAdmin validLevel(level) {
        S_levelFees[level] = fee;
        emit LevelFeeUpdated(level, fee);
    }

    function setStaffSalary(StaffRole _role, uint256 _salary) public onlyAdmin {
        S_staffSalaryByRole[_role] = _salary;
            //  emit StaffSalaryUpdated(StaffRole  _role , uint256 _salary);
    }


    function registerStudent(
        string  calldata _name,
        StudentLevel   _level,
        address _walletAdress
    )
        external
        payable
        onlyAdmin
        validLevel(_level)
        returns (uint256 studentId)
    {
        require(bytes(_name).length > 0, "Name Must Be Filled");
        require(_walletAdress != address(0), "Address Cannot Be Zer0 Address");
        uint256 requiredFee = S_levelFees[_level];
        require(msg.value >= requiredFee,  "Insufficient Fee Amount");

        S_studentCount++;
        studentId = S_studentCount;

        S_students[studentId] = Student({
            id:                   studentId,
            name:                 _name,
            walletAddress:        _walletAdress,
            levels:                _level,
            feePaid:              msg.value,
            isRegistered:         true,
            feeStatus:            PaymentStatus.PAID,
            paymentTimestamp:  block.timestamp,
            registrationDate:     block.timestamp
        });


        emit StudentRegistered(studentId, _walletAdress , _name, _level, msg.value);
    }

    function registerStaff(
        string    calldata _name,
        StaffRole _role,
        address   _walletAdress
    )
        external
        onlyAdmin
        returns (uint256 staffId)
    {
        require(bytes(_name).length > 0, "Name Must Be Filled");
        require(_walletAdress != address(0), "Address Cannot Be Zer0 Address");
        require(_role != StaffRole.NONE, "Invalid Role");

        S_staffCount++;
        staffId = S_staffCount;
        uint256 _salary = S_staffSalaryByRole[_role];

        Staff memory newStaff = Staff({
            id:                  staffId,
            name:                _name,
            walletAddress:       _walletAdress,
            roles:                _role,
            salary:              _salary,
            paymentStatus:          PaymentStatus.UNPAID,
            isRegistered:        true,
            paymentTimestamp:    0,
            registrationDate:    block.timestamp
        });
        S_staffs[staffId] = newStaff;
        S_staffArray.push(newStaff); 

        emit StaffRegistered(staffId, _walletAdress,  _name, _role );
    }

     function payFees(uint256 studentId)
        external
        payable
        studentNotExists(studentId)
    {
        
        Student storage student = S_students[studentId];
        require(msg.sender == student.walletAddress, "Not student wallet");
        uint256 requiredFee = S_levelFees[student.levels];
        require(msg.value >= requiredFee, "Insufficient Fee Amount");
        student.feeStatus            = PaymentStatus.PAID;
        student.feePaid += msg.value;
        student.feeStatus = PaymentStatus.PAID;
        student.paymentTimestamp = block.timestamp;

        emit FeesPaid(studentId, requiredFee);
    }

       function payStaff(uint256 staffId)
        external
        onlyAdmin
        staffNotExists(staffId)
        payable 
    {
        Staff storage staff = S_staffs[staffId];
        uint256 amount = staff.salary;
        require(amount > 0, "SMS: salary not set");
        require(address(this).balance >= amount, "SMS: insufficient contract balance");

        address staffWalletAddress = staff.walletAddress;
        staff.paymentStatus = PaymentStatus.PAID;
        staff.paymentTimestamp = block.timestamp;
        (bool success, ) = payable(staffWalletAddress).call{value: amount}("");

         require(success, "Salary Payment Failed");
        emit SalaryPaid(staffId, staffWalletAddress, amount);
    }
    
      function getStudent(uint256 studentId)
        public
        view
        studentNotExists(studentId)
        returns (Student memory)
    {
        return S_students[studentId];
    }
    function getStaff(uint256 staffId)
        external
        view
        staffNotExists(staffId)
        returns (Staff memory)
    {
        return S_staffs[staffId];
    }

    function getAllStaff() public view returns (Staff[] memory) {
        return S_staffArray;
    }
    }