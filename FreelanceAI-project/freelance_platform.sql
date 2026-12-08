IF DB_ID('FreelanceAI') IS NOT NULL
BEGIN
    ALTER DATABASE FreelanceAI SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE FreelanceAI;
END
GO
CREATE DATABASE FreelanceAI;
GO
USE FreelanceAI;
GO

CREATE TABLE Freelancer (
    FreelancerID  INT IDENTITY(1,1) CONSTRAINT PK_Freelancer PRIMARY KEY,
    FirstName     VARCHAR(50)  NOT NULL,
    LastName      VARCHAR(50)  NOT NULL,
    Email         VARCHAR(100) NOT NULL CONSTRAINT UQ_Freelancer_Email UNIQUE,
    Phone         VARCHAR(20)  NULL,
    Country       VARCHAR(50)  NOT NULL,
    HourlyRate    DECIMAL(8,2) NULL CONSTRAINT CK_Freelancer_Rate CHECK (HourlyRate > 0),
    Bio           VARCHAR(500) NULL,
    JoinDate      DATE         NOT NULL CONSTRAINT DF_Freelancer_Join DEFAULT GETDATE(),
    PasswordHash  VARCHAR(255) NULL,
    AccountStatus VARCHAR(15)  NOT NULL CONSTRAINT DF_Freelancer_Status DEFAULT 'Active'
                  CONSTRAINT CK_Freelancer_Status CHECK (AccountStatus IN ('Active','Suspended','Inactive'))
);

CREATE TABLE Client (
    ClientID         INT IDENTITY(1,1) CONSTRAINT PK_Client PRIMARY KEY,
    ClientName       VARCHAR(100) NOT NULL,
    OrganizationName VARCHAR(100) NULL,
    Email            VARCHAR(100) NOT NULL CONSTRAINT UQ_Client_Email UNIQUE,
    Phone            VARCHAR(20)  NULL,
    Country          VARCHAR(50)  NOT NULL,
    JoinDate         DATE         NOT NULL CONSTRAINT DF_Client_Join DEFAULT GETDATE(),
    PasswordHash     VARCHAR(255) NULL,
    AccountStatus    VARCHAR(15)  NOT NULL CONSTRAINT DF_Client_Status DEFAULT 'Active'
                     CONSTRAINT CK_Client_Status CHECK (AccountStatus IN ('Active','Suspended','Inactive'))
);

CREATE TABLE Staff (
    StaffID INT IDENTITY(1,1) CONSTRAINT PK_Staff PRIMARY KEY,
    FullName VARCHAR(100) NOT NULL,
    Email VARCHAR(100) NOT NULL CONSTRAINT UQ_Staff_Email UNIQUE,
    PasswordHash VARCHAR(255) NOT NULL,
    Role VARCHAR(15) NOT NULL CONSTRAINT CK_Staff_Role CHECK (Role IN ('Admin','Manager')),
    AccountStatus VARCHAR(15) NOT NULL CONSTRAINT DF_Staff_Status DEFAULT 'Active'
        CONSTRAINT CK_Staff_Status CHECK (AccountStatus IN ('Active','Suspended','Inactive'))
);

CREATE TABLE AISkill (
    SkillID     INT IDENTITY(1,1) CONSTRAINT PK_AISkill PRIMARY KEY,
    SkillName   VARCHAR(60)  NOT NULL CONSTRAINT UQ_AISkill_Name UNIQUE,
    Category    VARCHAR(40)  NOT NULL,
    Description VARCHAR(255) NULL
);

CREATE TABLE AIService (
    ServiceID   INT IDENTITY(1,1) CONSTRAINT PK_AIService PRIMARY KEY,
    ServiceName VARCHAR(80)  NOT NULL CONSTRAINT UQ_AIService_Name UNIQUE,
    Category    VARCHAR(40)  NOT NULL,
    Description VARCHAR(255) NULL,
    BasePrice   DECIMAL(10,2) NOT NULL CONSTRAINT CK_AIService_Price CHECK (BasePrice >= 0)
);

CREATE TABLE FreelancerSkill (
    FreelancerID     INT NOT NULL CONSTRAINT FK_FS_Freelancer REFERENCES Freelancer(FreelancerID),
    SkillID          INT NOT NULL CONSTRAINT FK_FS_Skill REFERENCES AISkill(SkillID),
    ProficiencyLevel VARCHAR(15) NOT NULL
                     CONSTRAINT CK_FS_Level CHECK (ProficiencyLevel IN ('Beginner','Intermediate','Expert')),
    YearsExperience  INT NOT NULL CONSTRAINT CK_FS_Years CHECK (YearsExperience >= 0),
    CONSTRAINT PK_FreelancerSkill PRIMARY KEY (FreelancerID, SkillID)
);

CREATE TABLE FreelancerService (
    FreelancerID INT NOT NULL CONSTRAINT FK_FSV_Freelancer REFERENCES Freelancer(FreelancerID),
    ServiceID    INT NOT NULL CONSTRAINT FK_FSV_Service REFERENCES AIService(ServiceID),
    ServiceRate  DECIMAL(10,2) NOT NULL CONSTRAINT CK_FSV_Rate CHECK (ServiceRate > 0),
    DeliveryDays INT NOT NULL CONSTRAINT CK_FSV_Days CHECK (DeliveryDays > 0),
    CONSTRAINT PK_FreelancerService PRIMARY KEY (FreelancerID, ServiceID)
);

CREATE TABLE Project (
    ProjectID   INT IDENTITY(1,1) CONSTRAINT PK_Project PRIMARY KEY,
    ClientID    INT NOT NULL CONSTRAINT FK_Project_Client REFERENCES Client(ClientID),
    ServiceID   INT NOT NULL CONSTRAINT FK_Project_Service REFERENCES AIService(ServiceID),
    Title       VARCHAR(120) NOT NULL,
    Description VARCHAR(1000) NULL,
    Requirements VARCHAR(2000) NULL,
    Budget      DECIMAL(10,2) NOT NULL CONSTRAINT CK_Project_Budget CHECK (Budget > 0),
    PostedDate  DATE NOT NULL CONSTRAINT DF_Project_Posted DEFAULT GETDATE(),
    Deadline    DATE NOT NULL,
    Status      VARCHAR(15) NOT NULL CONSTRAINT DF_Project_Status DEFAULT 'Open'
                CONSTRAINT CK_Project_Status CHECK (Status IN ('Open','Assigned','In Progress','Completed','Cancelled')),
    CONSTRAINT CK_Project_Dates CHECK (Deadline >= PostedDate)
);

CREATE TABLE ProjectSkill (
    ProjectID     INT NOT NULL CONSTRAINT FK_PS_Project REFERENCES Project(ProjectID),
    SkillID       INT NOT NULL CONSTRAINT FK_PS_Skill REFERENCES AISkill(SkillID),
    RequiredLevel VARCHAR(15) NOT NULL
                  CONSTRAINT CK_PS_Level CHECK (RequiredLevel IN ('Beginner','Intermediate','Expert')),
    CONSTRAINT PK_ProjectSkill PRIMARY KEY (ProjectID, SkillID)
);

CREATE TABLE Proposal (
    ProposalID    INT IDENTITY(1,1) CONSTRAINT PK_Proposal PRIMARY KEY,
    ProjectID     INT NOT NULL CONSTRAINT FK_Proposal_Project REFERENCES Project(ProjectID),
    FreelancerID  INT NOT NULL CONSTRAINT FK_Proposal_Freelancer REFERENCES Freelancer(FreelancerID),
    BidAmount     DECIMAL(10,2) NOT NULL CONSTRAINT CK_Proposal_Bid CHECK (BidAmount > 0),
    DeliveryDays  INT NOT NULL CONSTRAINT CK_Proposal_Days CHECK (DeliveryDays > 0),
    CoverLetter   VARCHAR(1000) NULL,
    SubmittedDate DATE NOT NULL CONSTRAINT DF_Proposal_Date DEFAULT GETDATE(),
    Status        VARCHAR(15) NOT NULL CONSTRAINT DF_Proposal_Status DEFAULT 'Pending'
                  CONSTRAINT CK_Proposal_Status CHECK (Status IN ('Pending','Accepted','Rejected','Withdrawn')),
    CONSTRAINT UQ_Proposal_ProjFree UNIQUE (ProjectID, FreelancerID)
);

CREATE TABLE Assignment (
    AssignmentID INT IDENTITY(1,1) CONSTRAINT PK_Assignment PRIMARY KEY,
    ProposalID   INT NOT NULL CONSTRAINT UQ_Assignment_Proposal UNIQUE
                 CONSTRAINT FK_Assignment_Proposal REFERENCES Proposal(ProposalID),
    StartDate    DATE NOT NULL,
    EndDate      DATE NULL,
    AgreedAmount DECIMAL(10,2) NOT NULL CONSTRAINT CK_Assignment_Amount CHECK (AgreedAmount > 0),
    Status       VARCHAR(15) NOT NULL CONSTRAINT DF_Assignment_Status DEFAULT 'In Progress'
                 CONSTRAINT CK_Assignment_Status CHECK (Status IN ('In Progress','Delivered','Completed','Cancelled')),
    CONSTRAINT CK_Assignment_Dates CHECK (EndDate IS NULL OR EndDate >= StartDate)
);

CREATE TABLE ProjectUpdate (
    UpdateID INT IDENTITY(1,1) CONSTRAINT PK_ProjectUpdate PRIMARY KEY,
    AssignmentID INT NOT NULL CONSTRAINT FK_ProjectUpdate_Assignment REFERENCES Assignment(AssignmentID),
    UpdateType VARCHAR(12) NOT NULL CONSTRAINT CK_ProjectUpdate_Type CHECK (UpdateType IN ('Progress','Delivery')),
    ProgressPercent TINYINT NOT NULL CONSTRAINT CK_ProjectUpdate_Percent CHECK (ProgressPercent BETWEEN 0 AND 100),
    Message VARCHAR(1000) NOT NULL,
    DeliveryURL VARCHAR(500) NULL,
    CreatedAt DATETIME2 NOT NULL CONSTRAINT DF_ProjectUpdate_Created DEFAULT SYSDATETIME(),
    CONSTRAINT CK_ProjectUpdate_Delivery CHECK (UpdateType <> 'Delivery' OR ProgressPercent = 100)
);

CREATE TABLE Payment (
    PaymentID     INT IDENTITY(1,1) CONSTRAINT PK_Payment PRIMARY KEY,
    AssignmentID  INT NOT NULL CONSTRAINT FK_Payment_Assignment REFERENCES Assignment(AssignmentID),
    Amount        DECIMAL(10,2) NOT NULL CONSTRAINT CK_Payment_Amount CHECK (Amount > 0),
    PaymentDate   DATE NOT NULL CONSTRAINT DF_Payment_Date DEFAULT GETDATE(),
    PaymentMethod VARCHAR(20) NOT NULL
                  CONSTRAINT CK_Payment_Method CHECK (PaymentMethod IN ('Card','Bank Transfer','PayPal')),
    PaymentStatus VARCHAR(15) NOT NULL CONSTRAINT DF_Payment_Status DEFAULT 'Completed'
                  CONSTRAINT CK_Payment_Status CHECK (PaymentStatus IN ('Pending','Completed','Failed','Refunded'))
);

CREATE TABLE Review (
    ReviewID     INT IDENTITY(1,1) CONSTRAINT PK_Review PRIMARY KEY,
    AssignmentID INT NOT NULL CONSTRAINT FK_Review_Assignment REFERENCES Assignment(AssignmentID),
    ReviewerType VARCHAR(10) NOT NULL CONSTRAINT CK_Review_Type CHECK (ReviewerType IN ('Client','Freelancer')),
    Rating       INT NOT NULL CONSTRAINT CK_Review_Rating CHECK (Rating BETWEEN 1 AND 5),
    Comment      VARCHAR(500) NULL,
    ReviewDate   DATE NOT NULL CONSTRAINT DF_Review_Date DEFAULT GETDATE(),
    CONSTRAINT UQ_Review_AssignType UNIQUE (AssignmentID, ReviewerType)
);

CREATE TABLE Complaint (
    ComplaintID  INT IDENTITY(1,1) CONSTRAINT PK_Complaint PRIMARY KEY,
    AssignmentID INT NOT NULL CONSTRAINT FK_Complaint_Assignment REFERENCES Assignment(AssignmentID),
    RaisedByType VARCHAR(10)  NOT NULL
                 CONSTRAINT CK_Complaint_Type CHECK (RaisedByType IN ('Client','Freelancer')),
    Subject      VARCHAR(100) NOT NULL,
    Details      VARCHAR(500) NULL,
    Status       VARCHAR(15)  NOT NULL CONSTRAINT DF_Complaint_Status DEFAULT 'Open'
                 CONSTRAINT CK_Complaint_Status CHECK (Status IN ('Open','Under Review','Resolved')),
    CreatedDate  DATE NOT NULL CONSTRAINT DF_Complaint_Created DEFAULT GETDATE(),
    ResolvedDate DATE NULL,
    Resolution   VARCHAR(500) NULL,
    CONSTRAINT CK_Complaint_Dates    CHECK (ResolvedDate IS NULL OR ResolvedDate >= CreatedDate),
    CONSTRAINT CK_Complaint_Resolved CHECK (Status <> 'Resolved' OR ResolvedDate IS NOT NULL)
);
GO

CREATE INDEX IX_ProjectUpdate_Assignment ON ProjectUpdate(AssignmentID, CreatedAt);
CREATE INDEX IX_Project_Status      ON Project(Status);
CREATE INDEX IX_Project_Client      ON Project(ClientID);
CREATE INDEX IX_Proposal_Freelancer ON Proposal(FreelancerID);
CREATE INDEX IX_Payment_Assignment  ON Payment(AssignmentID);
CREATE INDEX IX_Complaint_Assignment ON Complaint(AssignmentID);
CREATE INDEX IX_Complaint_Status    ON Complaint(Status);
GO

CREATE TRIGGER trg_Assignment_AfterInsert ON Assignment
AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    UPDATE p SET p.Status = 'Accepted'
    FROM Proposal p JOIN inserted i ON p.ProposalID = i.ProposalID;

    UPDATE p SET p.Status = 'Rejected'
    FROM Proposal p
    JOIN Proposal acc ON acc.ProjectID = p.ProjectID
    JOIN inserted i   ON i.ProposalID = acc.ProposalID
    WHERE p.ProposalID <> acc.ProposalID AND p.Status = 'Pending';

    UPDATE pr SET pr.Status = 'Assigned'
    FROM Project pr
    JOIN Proposal p ON p.ProjectID = pr.ProjectID
    JOIN inserted i ON i.ProposalID = p.ProposalID;
END
GO

CREATE TRIGGER trg_Payment_CheckTotal ON Payment
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1
        FROM Assignment a
        JOIN (SELECT AssignmentID, SUM(Amount) AS Paid
              FROM Payment WHERE PaymentStatus = 'Completed'
              GROUP BY AssignmentID) x ON x.AssignmentID = a.AssignmentID
        WHERE a.AssignmentID IN (SELECT AssignmentID FROM inserted)
          AND x.Paid > a.AgreedAmount)
    BEGIN
        RAISERROR('Total completed payments cannot be more than the agreed amount.', 16, 1);
        ROLLBACK TRANSACTION;
    END
END
GO

CREATE TRIGGER trg_Assignment_StatusChange ON Assignment
AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF UPDATE(Status)
    BEGIN
        UPDATE pr
        SET pr.Status = CASE i.Status WHEN 'Completed' THEN 'Completed'
                                      WHEN 'Cancelled' THEN 'Cancelled'
                                      WHEN 'Delivered' THEN 'In Progress'
                                      ELSE 'In Progress' END
        FROM Project pr
        JOIN Proposal p ON p.ProjectID = pr.ProjectID
        JOIN inserted i ON i.ProposalID = p.ProposalID;
    END
END
GO

CREATE TRIGGER trg_Review_OnlyCompleted ON Review
AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i
               JOIN Assignment a ON a.AssignmentID = i.AssignmentID
               WHERE a.Status <> 'Completed')
    BEGIN
        RAISERROR('A review can only be added after the assignment is completed.', 16, 1);
        ROLLBACK TRANSACTION;
    END
END
GO

INSERT INTO Freelancer (FirstName, LastName, Email, Phone, Country, HourlyRate, Bio, JoinDate, AccountStatus) VALUES
('Nimal','Perera','nimal.perera@mail.com','0771234501','Sri Lanka',35.00,'ML engineer who loves predictive models.','2025-06-01','Active'),
('Ayesha','Fernando','ayesha.f@mail.com','0771234502','Sri Lanka',40.00,'NLP and chatbot developer.','2025-06-10','Active'),
('Rahul','Sharma','rahul.sharma@mail.com','9198765403','India',30.00,'Data analyst, Power BI and SQL.','2025-07-02','Active'),
('Emily','Carter','emily.carter@mail.com','447700900404','United Kingdom',65.00,'Deep learning researcher.','2025-07-15','Active'),
('Kasun','Silva','kasun.silva@mail.com','0771234505','Sri Lanka',28.00,'Computer vision with OpenCV.','2025-08-01','Active'),
('Sara','Ahmed','sara.ahmed@mail.com','971500000406','United Arab Emirates',55.00,'Generative AI and LLM specialist.','2025-08-20','Active'),
('David','Chen','david.chen@mail.com','6591234507','Singapore',70.00,'Senior CV and deep learning expert.','2025-09-05','Active'),
('Maria','Gonzalez','maria.g@mail.com','34600000408','Spain',50.00,'Forecasting and ML consultant.','2025-09-18','Active'),
('Tharindu','Jayasinghe','tharindu.j@mail.com','0771234509','Sri Lanka',32.00,'Junior data analyst.','2025-10-01','Active'),
('John','Smith','john.smith@mail.com','12025550110','United States',80.00,'AI consultant (currently inactive).','2025-10-12','Inactive');

INSERT INTO Client (ClientName, OrganizationName, Email, Phone, Country, JoinDate, AccountStatus) VALUES
('Amal Wijesinghe','BrightTech Solutions','amal@brighttech.com','0112345601','Sri Lanka','2025-06-05','Active'),
('Priya Nair','MediCare Analytics','priya@medicare.in','9188888802','India','2025-06-20','Active'),
('James Wilson',NULL,'james.wilson@mail.com','447700900603','United Kingdom','2025-07-01','Active'),
('Sophie Martin','RetailX','sophie@retailx.fr','33600000604','France','2025-07-25','Active'),
('Lakmal Gunawardena','Ceylon Logistics','lakmal@ceylonlog.lk','0112345605','Sri Lanka','2025-08-10','Active'),
('Olivia Brown','EduSmart Academy','olivia@edusmart.au','61400000606','Australia','2025-09-01','Active'),
('Mohamed Rashid','FinSecure Bank','rashid@finsecure.ae','971500000607','United Arab Emirates','2025-09-15','Active'),
('Chen Wei','SmartFarm Ltd','chen@smartfarm.sg','6598765608','Singapore','2025-10-02','Active'),
('Anna Muller','AutoDrive GmbH','anna@autodrive.de','49170000609','Germany','2025-10-20','Active'),
('Daniel Lee',NULL,'daniel.lee@mail.com','12025550610','United States','2025-11-03','Active');

UPDATE Freelancer SET PasswordHash='pbkdf2_sha256:260000:NeuralGigDemoSalt2026:fd74715f5c1891415c159fec32f58ed994ba295b7980519d901e83f15e447562' WHERE Email='nimal.perera@mail.com';
UPDATE Client SET PasswordHash='pbkdf2_sha256:260000:NeuralGigDemoSalt2026:fd74715f5c1891415c159fec32f58ed994ba295b7980519d901e83f15e447562' WHERE Email='amal@brighttech.com';
INSERT INTO Staff (FullName, Email, PasswordHash, Role, AccountStatus) VALUES
('NeuralGig Administrator','admin@neuralgig.com','pbkdf2_sha256:260000:NeuralGigDemoSalt2026:fd74715f5c1891415c159fec32f58ed994ba295b7980519d901e83f15e447562','Admin','Active'),
('NeuralGig Manager','manager@neuralgig.com','pbkdf2_sha256:260000:NeuralGigDemoSalt2026:fd74715f5c1891415c159fec32f58ed994ba295b7980519d901e83f15e447562','Manager','Active'),
('Operations Admin 02','admin02@neuralgig.com','pbkdf2_sha256:260000:NeuralGigDemoSalt2026:fd74715f5c1891415c159fec32f58ed994ba295b7980519d901e83f15e447562','Admin','Active'),
('Operations Admin 03','admin03@neuralgig.com','pbkdf2_sha256:260000:NeuralGigDemoSalt2026:fd74715f5c1891415c159fec32f58ed994ba295b7980519d901e83f15e447562','Admin','Active'),
('Operations Admin 04','admin04@neuralgig.com','pbkdf2_sha256:260000:NeuralGigDemoSalt2026:fd74715f5c1891415c159fec32f58ed994ba295b7980519d901e83f15e447562','Admin','Active'),
('Operations Admin 05','admin05@neuralgig.com','pbkdf2_sha256:260000:NeuralGigDemoSalt2026:fd74715f5c1891415c159fec32f58ed994ba295b7980519d901e83f15e447562','Admin','Active'),
('Platform Manager 02','manager02@neuralgig.com','pbkdf2_sha256:260000:NeuralGigDemoSalt2026:fd74715f5c1891415c159fec32f58ed994ba295b7980519d901e83f15e447562','Manager','Active'),
('Platform Manager 03','manager03@neuralgig.com','pbkdf2_sha256:260000:NeuralGigDemoSalt2026:fd74715f5c1891415c159fec32f58ed994ba295b7980519d901e83f15e447562','Manager','Active'),
('Platform Manager 04','manager04@neuralgig.com','pbkdf2_sha256:260000:NeuralGigDemoSalt2026:fd74715f5c1891415c159fec32f58ed994ba295b7980519d901e83f15e447562','Manager','Active'),
('Platform Manager 05','manager05@neuralgig.com','pbkdf2_sha256:260000:NeuralGigDemoSalt2026:fd74715f5c1891415c159fec32f58ed994ba295b7980519d901e83f15e447562','Manager','Active');

INSERT INTO AISkill (SkillName, Category, Description) VALUES
('Python','Machine Learning','Python programming for AI work'),
('Scikit-learn','Machine Learning','Classic ML algorithms and pipelines'),
('Time Series Forecasting','Machine Learning','Forecasting demand and trends'),
('TensorFlow','Deep Learning','Neural network development with TensorFlow'),
('PyTorch','Deep Learning','Neural network development with PyTorch'),
('Transformers NLP','Natural Language Processing','Text models using transformers'),
('OpenCV','Computer Vision','Image processing with OpenCV'),
('Object Detection','Computer Vision','Detecting objects in images and video'),
('Prompt Engineering','Generative AI','Designing prompts for large language models'),
('LLM Fine-Tuning','Generative AI','Adapting language models to new data'),
('Power BI','Data Analytics','Dashboards and business reports'),
('SQL Data Cleaning','Data Analytics','Preparing and cleaning data with SQL');

INSERT INTO AIService (ServiceName, Category, Description, BasePrice) VALUES
('Predictive Model Development','Machine Learning','Build and test a prediction model',800.00),
('Customer Churn Analysis','Machine Learning','Find customers likely to leave',500.00),
('Deep Learning Model Training','Deep Learning','Train and tune neural networks',1200.00),
('Chatbot Development','Natural Language Processing','Build a customer support chatbot',700.00),
('Sentiment Analysis','Natural Language Processing','Analyse opinions in text',400.00),
('Image Recognition System','Computer Vision','Classify images automatically',1000.00),
('Object Detection Solution','Computer Vision','Detect objects in images and video',1100.00),
('Generative AI Content Tool','Generative AI','Tool that generates text or images',900.00),
('LLM Fine-Tuning','Generative AI','Fine-tune a language model on company data',1500.00),
('Business Dashboard and Analytics','Data Analytics','Interactive dashboards and reports',450.00);

INSERT INTO FreelancerSkill (FreelancerID, SkillID, ProficiencyLevel, YearsExperience) VALUES
(1,1,'Expert',5),(1,2,'Expert',4),(1,3,'Intermediate',2),
(2,6,'Expert',4),(2,9,'Expert',2),(2,10,'Intermediate',2),(2,1,'Expert',4),
(3,11,'Expert',5),(3,12,'Expert',6),(3,1,'Intermediate',3),
(4,4,'Expert',6),(4,5,'Expert',5),(4,7,'Intermediate',3),
(5,7,'Expert',4),(5,8,'Intermediate',2),(5,1,'Intermediate',3),
(6,6,'Intermediate',3),(6,10,'Expert',3),(6,9,'Expert',2),
(7,5,'Expert',7),(7,4,'Expert',6),(7,8,'Expert',5),(7,7,'Expert',5),
(8,2,'Expert',5),(8,3,'Expert',4),(8,12,'Intermediate',3),
(9,1,'Beginner',1),(9,11,'Intermediate',2),(9,12,'Intermediate',2),
(10,9,'Intermediate',1),(10,1,'Intermediate',2);

INSERT INTO FreelancerService (FreelancerID, ServiceID, ServiceRate, DeliveryDays) VALUES
(1,1,750.00,14),(1,2,480.00,7),
(2,4,680.00,12),(2,5,380.00,6),(2,9,1450.00,20),
(3,10,430.00,5),
(4,3,1250.00,21),(4,6,1050.00,18),
(5,6,950.00,16),(5,7,1050.00,20),
(6,8,880.00,10),(6,9,1500.00,22),
(7,3,1300.00,25),(7,7,1150.00,21),
(8,1,820.00,15),(8,2,520.00,8),
(9,10,400.00,6);

INSERT INTO Project (ClientID, ServiceID, Title, Description, Budget, PostedDate, Deadline) VALUES
(1,4,'Customer Support Chatbot','Chatbot to answer common support questions.',900.00,'2026-01-10','2026-02-28'),
(2,1,'Patient Readmission Prediction','Model to predict hospital readmissions.',1000.00,'2026-01-20','2026-03-15'),
(3,10,'Sales Dashboard in Power BI','Monthly sales dashboard for a small shop.',500.00,'2026-02-01','2026-03-01'),
(4,6,'Product Image Recognition','Recognise products from shelf photos.',1200.00,'2026-02-15','2026-04-30'),
(5,2,'Delivery Churn Analysis','Find why customers stop ordering deliveries.',600.00,'2026-03-01','2026-04-15'),
(6,5,'Student Feedback Sentiment Analysis','Analyse student feedback comments.',450.00,'2026-03-10','2026-04-20'),
(7,1,'Credit Risk Scoring Model','Score loan applicants by risk.',1500.00,'2026-04-01','2026-06-30'),
(8,7,'Crop Disease Detection','Detect crop diseases from drone images.',1300.00,'2026-05-01','2026-07-31'),
(9,9,'Fine-Tune LLM for Car Manuals','Fine-tune an LLM on technical manuals.',1800.00,'2026-09-20','2026-12-30'),
(10,8,'Marketing Content Generator','Generate marketing text from product data.',1000.00,'2026-10-05','2026-12-15'),
(1,10,'HR Analytics Dashboard','Dashboard for staff turnover and hiring.',550.00,'2026-11-10','2026-12-31'),
(5,3,'Route Optimisation Deep Model','Deep model to suggest delivery routes.',1400.00,'2026-11-15','2027-01-31'),
(3,4,'Website FAQ Bot','Small FAQ bot for a website.',400.00,'2026-05-20','2026-06-30');

UPDATE Project SET Requirements = CASE ProjectID
 WHEN 1 THEN 'Build a supervised churn prediction model; document features, validation metrics and reproducible training steps.'
 WHEN 2 THEN 'Create a multilingual customer-support chatbot with intent detection, escalation and test conversations.'
 WHEN 3 THEN 'Prepare an executive analytics dashboard with cleaned source data, KPIs and exportable visualisations.'
 WHEN 4 THEN 'Train and evaluate an image classification model; provide confusion matrix and deployment notes.'
 WHEN 5 THEN 'Develop a forecasting pipeline with seasonal evaluation and a documented data dictionary.'
 WHEN 6 THEN 'Build a secure document search prototype using embeddings, retrieval and grounded answer citations.'
 WHEN 7 THEN 'Create an object detection proof of concept and provide test results across varied lighting conditions.'
 WHEN 8 THEN 'Deliver a recommendation model with offline evaluation and an explanation of ranking features.'
 WHEN 9 THEN 'Build an NLP classification service with API documentation and sample requests.'
 WHEN 10 THEN 'Analyse transactional data and provide a reproducible notebook plus stakeholder summary.'
 ELSE 'Provide a documented AI solution with test results, source code and handover instructions.' END;
INSERT INTO ProjectSkill (ProjectID, SkillID, RequiredLevel) VALUES
(1,6,'Expert'),(1,1,'Intermediate'),
(2,2,'Expert'),(2,1,'Expert'),
(3,11,'Expert'),(3,12,'Intermediate'),
(4,4,'Expert'),(4,7,'Intermediate'),
(5,1,'Intermediate'),(5,2,'Intermediate'),(5,12,'Beginner'),
(6,6,'Intermediate'),
(7,2,'Expert'),(7,3,'Intermediate'),
(8,7,'Expert'),(8,8,'Intermediate'),(8,5,'Intermediate'),
(9,10,'Expert'),(9,9,'Intermediate'),(9,6,'Intermediate'),
(10,9,'Expert'),
(11,11,'Intermediate'),(11,12,'Intermediate'),
(12,5,'Expert'),(12,4,'Intermediate'),
(13,6,'Beginner');

INSERT INTO Proposal (ProjectID, FreelancerID, BidAmount, DeliveryDays, CoverLetter, SubmittedDate) VALUES
(1,2,850.00,12,'I have built several chatbots with transformers.','2026-01-12'),
(1,6,900.00,14,'I can build the chatbot with an LLM.','2026-01-13'),
(2,1,950.00,15,'Experienced in healthcare prediction models.','2026-01-22'),
(2,8,980.00,16,'I can deliver a tuned model with a report.','2026-01-23'),
(3,3,480.00,7,'Power BI is my main tool.','2026-02-03'),
(3,9,450.00,10,'I can create the dashboard at a low price.','2026-02-04'),
(4,4,1150.00,20,'Deep learning image models are my area.','2026-02-17'),
(4,5,1100.00,21,'I have done many OpenCV projects.','2026-02-18'),
(4,7,1250.00,22,'Senior CV engineer, high accuracy guaranteed.','2026-02-18'),
(5,8,580.00,8,'Churn analysis is my speciality.','2026-03-03'),
(5,1,600.00,9,'I can use scikit-learn for this.','2026-03-04'),
(6,2,420.00,6,'Quick sentiment pipeline with transformers.','2026-03-12'),
(7,8,1450.00,25,'I have built scoring models before.','2026-04-03'),
(7,1,1500.00,28,'I will deliver a documented model.','2026-04-04'),
(8,7,1250.00,24,'I have worked on drone image detection.','2026-05-03'),
(8,5,1300.00,25,'OpenCV and detection experience.','2026-05-04'),
(9,6,1700.00,25,'LLM fine-tuning is my main work.','2026-09-22'),
(9,2,1750.00,28,'I can fine-tune and evaluate the model.','2026-09-23'),
(10,6,950.00,12,'I can build a content generator quickly.','2026-10-07'),
(11,3,520.00,7,'HR dashboards in Power BI.','2026-11-12'),
(11,9,500.00,9,'I can finish this in nine days.','2026-11-13'),
(12,4,1350.00,22,'Route models with PyTorch.','2026-11-17'),
(12,7,1400.00,24,'I can build and tune the route model.','2026-11-18');

INSERT INTO Assignment (ProposalID, StartDate, EndDate, AgreedAmount, Status) VALUES
(1,'2026-01-15',NULL,850.00,'In Progress'),
(3,'2026-01-25',NULL,950.00,'In Progress'),
(5,'2026-02-05',NULL,480.00,'In Progress'),
(7,'2026-02-20',NULL,1150.00,'In Progress'),
(10,'2026-03-05',NULL,580.00,'In Progress'),
(12,'2026-03-15',NULL,420.00,'In Progress'),
(13,'2026-04-05',NULL,1450.00,'In Progress'),
(15,'2026-05-05',NULL,1250.00,'In Progress'),
(17,'2026-09-25',NULL,1700.00,'In Progress'),
(19,'2026-10-10',NULL,950.00,'In Progress');

UPDATE Assignment SET EndDate='2026-02-25', Status='Completed' WHERE AssignmentID=1;
UPDATE Assignment SET EndDate='2026-03-10', Status='Completed' WHERE AssignmentID=2;
UPDATE Assignment SET EndDate='2026-02-26', Status='Completed' WHERE AssignmentID=3;
UPDATE Assignment SET EndDate='2026-04-25', Status='Completed' WHERE AssignmentID=4;
UPDATE Assignment SET EndDate='2026-04-12', Status='Completed' WHERE AssignmentID=5;
UPDATE Assignment SET EndDate='2026-04-18', Status='Completed' WHERE AssignmentID=6;
UPDATE Assignment SET EndDate='2026-06-25', Status='Completed' WHERE AssignmentID=7;
UPDATE Assignment SET EndDate='2026-07-28', Status='Completed' WHERE AssignmentID=8;

INSERT INTO ProjectUpdate (AssignmentID, UpdateType, ProgressPercent, Message, DeliveryURL) VALUES
(1,'Progress',25,'Initial data inspection and project setup.',NULL),
(1,'Progress',60,'Baseline model training completed.',NULL),
(2,'Progress',35,'Collected and cleaned the training dataset.',NULL),
(3,'Progress',50,'Prototype dashboard prepared.',NULL),
(4,'Progress',70,'Model validation is underway.',NULL),
(5,'Progress',40,'API integration and testing started.',NULL),
(6,'Progress',20,'Requirements and data sources reviewed.',NULL),
(7,'Progress',65,'Core implementation completed; testing continues.',NULL),
(8,'Progress',80,'Final quality checks underway.',NULL),
(9,'Progress',30,'Initial solution architecture completed.',NULL),
(10,'Progress',15,'Project kickoff and data review completed.',NULL);

UPDATE Project  SET Status='Cancelled' WHERE ProjectID=13;
UPDATE Proposal SET Status='Withdrawn' WHERE ProposalID=23;

INSERT INTO Payment (AssignmentID, Amount, PaymentDate, PaymentMethod, PaymentStatus) VALUES
(1,425.00,'2026-01-15','Card','Completed'),(1,425.00,'2026-02-26','Card','Completed'),
(2,475.00,'2026-01-26','Bank Transfer','Completed'),(2,475.00,'2026-03-11','Bank Transfer','Completed'),
(3,480.00,'2026-02-27','PayPal','Completed'),
(4,575.00,'2026-02-21','Card','Completed'),(4,575.00,'2026-04-26','Card','Completed'),
(5,290.00,'2026-03-06','PayPal','Completed'),(5,290.00,'2026-04-13','PayPal','Completed'),
(6,420.00,'2026-04-19','Card','Completed'),
(7,725.00,'2026-04-06','Bank Transfer','Completed'),(7,725.00,'2026-06-26','Bank Transfer','Completed'),
(8,625.00,'2026-05-06','Card','Completed'),(8,625.00,'2026-07-29','Card','Completed'),
(9,850.00,'2026-09-26','Bank Transfer','Completed'),(9,850.00,'2026-11-20','Bank Transfer','Pending'),
(10,475.00,'2026-10-11','Card','Completed'),(10,475.00,'2026-11-01','PayPal','Failed');

INSERT INTO Review (AssignmentID, ReviewerType, Rating, Comment, ReviewDate) VALUES
(1,'Client',5,'Excellent chatbot, delivered on time.','2026-02-27'),
(1,'Freelancer',5,'Clear requirements and quick payment.','2026-02-27'),
(2,'Client',4,'Good model, report could be shorter.','2026-03-12'),
(2,'Freelancer',5,'Very responsive client.','2026-03-12'),
(3,'Client',5,'Dashboard exactly as requested.','2026-02-28'),
(3,'Freelancer',4,'Good client, small scope changes.','2026-02-28'),
(4,'Client',5,'Great accuracy on product images.','2026-04-27'),
(5,'Client',4,'Useful insights, a bit late.','2026-04-14'),
(6,'Client',5,'Fast and accurate analysis.','2026-04-20'),
(7,'Client',4,'Solid scoring model.','2026-06-27'),
(7,'Freelancer',5,'Professional and polite.','2026-06-27'),
(8,'Client',5,'Detection works very well on our images.','2026-07-30'),
(8,'Freelancer',4,'Good communication from the client.','2026-07-30');

INSERT INTO Complaint (AssignmentID, RaisedByType, Subject, Details, Status, CreatedDate, ResolvedDate, Resolution) VALUES
(1,'Freelancer','Late payment','The second instalment arrived two days late.','Resolved','2026-02-28','2026-03-02','Client reminded about the payment schedule.'),
(2,'Client','Report too long','The final report is longer than the agreed scope.','Resolved','2026-03-12','2026-03-14','Freelancer shortened the report.'),
(3,'Freelancer','Scope change','Client asked for extra charts without extra pay.','Resolved','2026-02-20','2026-02-24','Extra work agreed for a small fixed fee.'),
(4,'Client','Delivery delay','The model was delivered five days after the agreed date.','Under Review','2026-04-27',NULL,NULL),
(5,'Client','Missing documentation','No user guide was supplied with the analysis.','Open','2026-04-14',NULL,NULL),
(6,'Freelancer','Unclear requirements','The requirements changed twice during the work.','Resolved','2026-03-20','2026-03-22','Both sides signed one requirements document.'),
(7,'Client','Low accuracy','Model accuracy is lower than promised in the proposal.','Resolved','2026-06-27','2026-06-30','Freelancer retrained the model.'),
(8,'Freelancer','Slow communication','The client replies very slowly to messages.','Open','2026-07-30',NULL,NULL),
(9,'Client','No progress updates','No progress update for two weeks.','Under Review','2026-10-20',NULL,NULL),
(10,'Freelancer','Failed payment','The second payment failed and was not retried.','Open','2026-11-03',NULL,NULL);
GO

CREATE FUNCTION dbo.fn_PlatformFee (@Amount DECIMAL(10,2))
RETURNS DECIMAL(10,2) AS
BEGIN
    RETURN ROUND(@Amount * 0.10, 2);
END
GO

CREATE FUNCTION dbo.fn_FreelancerAvgRating (@FreelancerID INT)
RETURNS DECIMAL(3,2) AS
BEGIN
    DECLARE @Avg DECIMAL(3,2);
    SELECT @Avg = AVG(CAST(r.Rating AS DECIMAL(5,2)))
    FROM Review r
    JOIN Assignment a ON a.AssignmentID = r.AssignmentID
    JOIN Proposal p   ON p.ProposalID = a.ProposalID
    WHERE p.FreelancerID = @FreelancerID AND r.ReviewerType = 'Client';
    RETURN ISNULL(@Avg, 0);
END
GO

CREATE FUNCTION dbo.fn_OutstandingAmount (@AssignmentID INT)
RETURNS DECIMAL(10,2) AS
BEGIN
    DECLARE @Agreed DECIMAL(10,2), @Paid DECIMAL(10,2);
    SELECT @Agreed = AgreedAmount FROM Assignment WHERE AssignmentID = @AssignmentID;
    SELECT @Paid = ISNULL(SUM(Amount),0) FROM Payment
    WHERE AssignmentID = @AssignmentID AND PaymentStatus = 'Completed';
    RETURN ISNULL(@Agreed,0) - @Paid;
END
GO

CREATE FUNCTION dbo.fn_FreelancersWithSkill (@SkillID INT, @MinLevel VARCHAR(15))
RETURNS TABLE AS
RETURN
(
    SELECT f.FreelancerID, f.FirstName + ' ' + f.LastName AS FreelancerName,
           f.Country, fs.ProficiencyLevel, fs.YearsExperience, f.HourlyRate
    FROM FreelancerSkill fs
    JOIN Freelancer f ON f.FreelancerID = fs.FreelancerID
    WHERE fs.SkillID = @SkillID AND f.AccountStatus = 'Active'
      AND CASE fs.ProficiencyLevel WHEN 'Beginner' THEN 1 WHEN 'Intermediate' THEN 2 ELSE 3 END >=
          CASE @MinLevel           WHEN 'Beginner' THEN 1 WHEN 'Intermediate' THEN 2 ELSE 3 END
);
GO

CREATE VIEW vw_FreelancerProjectSummary AS
SELECT f.FreelancerID,
       f.FirstName + ' ' + f.LastName AS FreelancerName,
       f.Country,
       COUNT(DISTINCT p.ProposalID)                                      AS ProposalsSent,
       COUNT(DISTINCT a.AssignmentID)                                    AS ProjectsAssigned,
       COUNT(DISTINCT CASE WHEN a.Status='Completed' THEN a.AssignmentID END) AS ProjectsCompleted,
       ISNULL(SUM(CASE WHEN pay.PaymentStatus='Completed' THEN pay.Amount END),0) AS TotalEarned,
       dbo.fn_FreelancerAvgRating(f.FreelancerID)                       AS AvgRating
FROM Freelancer f
LEFT JOIN Proposal p    ON p.FreelancerID = f.FreelancerID
LEFT JOIN Assignment a  ON a.ProposalID = p.ProposalID
LEFT JOIN Payment pay   ON pay.AssignmentID = a.AssignmentID
GROUP BY f.FreelancerID, f.FirstName, f.LastName, f.Country;
GO

CREATE VIEW vw_ClientProjectSummary AS
SELECT c.ClientID, c.ClientName, ISNULL(c.OrganizationName,'Individual') AS Organization,
       COUNT(DISTINCT pr.ProjectID) AS ProjectsPosted,
       COUNT(DISTINCT CASE WHEN pr.Status='Open' THEN pr.ProjectID END)      AS OpenProjects,
       COUNT(DISTINCT CASE WHEN pr.Status='Completed' THEN pr.ProjectID END) AS CompletedProjects,
       ISNULL(SUM(pr.Budget),0) AS TotalBudget
FROM Client c
LEFT JOIN Project pr ON pr.ClientID = c.ClientID
GROUP BY c.ClientID, c.ClientName, c.OrganizationName;
GO

CREATE VIEW vw_ProjectPaymentSummary AS
SELECT a.AssignmentID, pr.ProjectID, pr.Title,
       c.ClientName,
       f.FirstName + ' ' + f.LastName AS FreelancerName,
       a.AgreedAmount,
       ISNULL((SELECT SUM(Amount) FROM Payment x
               WHERE x.AssignmentID = a.AssignmentID AND x.PaymentStatus='Completed'),0) AS AmountPaid,
       dbo.fn_OutstandingAmount(a.AssignmentID) AS Outstanding,
       dbo.fn_PlatformFee(a.AgreedAmount)       AS PlatformFee,
       a.Status AS AssignmentStatus,
       pr.ClientID, p.FreelancerID
FROM Assignment a
JOIN Proposal p   ON p.ProposalID = a.ProposalID
JOIN Project pr   ON pr.ProjectID = p.ProjectID
JOIN Client c     ON c.ClientID = pr.ClientID
JOIN Freelancer f ON f.FreelancerID = p.FreelancerID;
GO

CREATE VIEW vw_ServiceReport AS
SELECT s.ServiceID, s.ServiceName, s.Category,
       COUNT(pr.ProjectID)          AS TotalProjects,
       ISNULL(SUM(pr.Budget),0)     AS TotalBudget,
       ISNULL(AVG(pr.Budget),0)     AS AvgBudget
FROM AIService s
LEFT JOIN Project pr ON pr.ServiceID = s.ServiceID
GROUP BY s.ServiceID, s.ServiceName, s.Category;
GO

CREATE VIEW vw_OpenProjects AS
SELECT pr.ProjectID, pr.Title, c.ClientName, s.ServiceName, pr.Budget, pr.Deadline,
       (SELECT COUNT(*) FROM Proposal p WHERE p.ProjectID = pr.ProjectID) AS ProposalCount
FROM Project pr
JOIN Client c     ON c.ClientID = pr.ClientID
JOIN AIService s  ON s.ServiceID = pr.ServiceID
WHERE pr.Status = 'Open';
GO

CREATE VIEW vw_ProjectStatusSummary AS
SELECT Status, COUNT(*) AS TotalProjects, ISNULL(SUM(Budget),0) AS TotalBudget
FROM Project
GROUP BY Status;
GO

CREATE VIEW vw_ProposalOverview AS
SELECT p.ProposalID, p.ProjectID, pr.Title, pr.ClientID, c.ClientName,
       p.FreelancerID, f.FirstName + ' ' + f.LastName AS FreelancerName,
       p.BidAmount, p.DeliveryDays, p.CoverLetter, p.SubmittedDate,
       p.Status, pr.Status AS ProjectStatus, pr.Budget
FROM Proposal p
JOIN Project pr   ON pr.ProjectID = p.ProjectID
JOIN Client c     ON c.ClientID = pr.ClientID
JOIN Freelancer f ON f.FreelancerID = p.FreelancerID;
GO

CREATE VIEW vw_PaymentDetail AS
SELECT pay.PaymentID, pay.AssignmentID, pr.Title, pr.ClientID, c.ClientName,
       p.FreelancerID, f.FirstName + ' ' + f.LastName AS FreelancerName,
       pay.Amount, pay.PaymentDate, pay.PaymentMethod, pay.PaymentStatus
FROM Payment pay
JOIN Assignment a ON a.AssignmentID = pay.AssignmentID
JOIN Proposal p   ON p.ProposalID = a.ProposalID
JOIN Project pr   ON pr.ProjectID = p.ProjectID
JOIN Client c     ON c.ClientID = pr.ClientID
JOIN Freelancer f ON f.FreelancerID = p.FreelancerID;
GO

CREATE VIEW vw_ComplaintOverview AS
SELECT cp.ComplaintID, cp.AssignmentID, pr.Title, pr.ClientID, c.ClientName,
       p.FreelancerID, f.FirstName + ' ' + f.LastName AS FreelancerName,
       cp.RaisedByType, cp.Subject, cp.Details, cp.Status,
       cp.CreatedDate, cp.ResolvedDate, cp.Resolution
FROM Complaint cp
JOIN Assignment a ON a.AssignmentID = cp.AssignmentID
JOIN Proposal p   ON p.ProposalID = a.ProposalID
JOIN Project pr   ON pr.ProjectID = p.ProjectID
JOIN Client c     ON c.ClientID = pr.ClientID
JOIN Freelancer f ON f.FreelancerID = p.FreelancerID;
GO

CREATE PROCEDURE sp_RegisterProject
    @ClientID INT, @ServiceID INT, @Title VARCHAR(120), @Description VARCHAR(1000), @Requirements VARCHAR(2000),
    @Budget DECIMAL(10,2), @Deadline DATE, @NewProjectID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM Client WHERE ClientID=@ClientID AND AccountStatus='Active')
        THROW 50001, 'Client does not exist or is not active.', 1;
    IF NOT EXISTS (SELECT 1 FROM AIService WHERE ServiceID=@ServiceID)
        THROW 50002, 'The selected AI service does not exist.', 1;
    IF @Deadline < CAST(GETDATE() AS DATE)
        THROW 50003, 'Deadline cannot be in the past.', 1;
    INSERT INTO Project (ClientID, ServiceID, Title, Description, Requirements, Budget, PostedDate, Deadline, Status)
    VALUES (@ClientID, @ServiceID, @Title, @Description, @Requirements, @Budget, CAST(GETDATE() AS DATE), @Deadline, 'Open');
    SET @NewProjectID = SCOPE_IDENTITY();
END
GO

CREATE PROCEDURE sp_SubmitProposal
    @ProjectID INT, @FreelancerID INT, @BidAmount DECIMAL(10,2),
    @DeliveryDays INT, @CoverLetter VARCHAR(1000)
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM Project WHERE ProjectID=@ProjectID AND Status='Open')
        THROW 50011, 'Project is not open for proposals.', 1;
    IF NOT EXISTS (SELECT 1 FROM Freelancer WHERE FreelancerID=@FreelancerID AND AccountStatus='Active')
        THROW 50012, 'Freelancer does not exist or is not active.', 1;
    IF EXISTS (SELECT 1 FROM Proposal WHERE ProjectID=@ProjectID AND FreelancerID=@FreelancerID)
        THROW 50013, 'This freelancer has already sent a proposal for this project.', 1;
    INSERT INTO Proposal (ProjectID, FreelancerID, BidAmount, DeliveryDays, CoverLetter, SubmittedDate, Status)
    VALUES (@ProjectID, @FreelancerID, @BidAmount, @DeliveryDays, @CoverLetter, CAST(GETDATE() AS DATE), 'Pending');
END
GO

CREATE PROCEDURE sp_AssignFreelancer
    @ProposalID INT, @StartDate DATE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ProjectID INT, @Bid DECIMAL(10,2), @PStatus VARCHAR(15);
    SELECT @ProjectID = ProjectID, @Bid = BidAmount, @PStatus = Status
    FROM Proposal WHERE ProposalID = @ProposalID;
    IF @ProjectID IS NULL THROW 50021, 'Proposal not found.', 1;
    IF @PStatus <> 'Pending' THROW 50022, 'Only pending proposals can be accepted.', 1;
    IF (SELECT Status FROM Project WHERE ProjectID=@ProjectID) <> 'Open'
        THROW 50023, 'This project already has a freelancer or is closed.', 1;
    INSERT INTO Assignment (ProposalID, StartDate, EndDate, AgreedAmount, Status)
    VALUES (@ProposalID, @StartDate, NULL, @Bid, 'In Progress');
END
GO

CREATE PROCEDURE sp_RecordPayment
    @AssignmentID INT, @Amount DECIMAL(10,2), @Method VARCHAR(20), @Status VARCHAR(15) = 'Completed'
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM Assignment WHERE AssignmentID=@AssignmentID)
        THROW 50031, 'Assignment not found.', 1;
    IF (SELECT Status FROM Assignment WHERE AssignmentID=@AssignmentID) <> 'Completed'
        THROW 50033, 'Payment can be recorded only after the client approves the delivered work.', 1;
    IF @Status = 'Completed' AND @Amount > dbo.fn_OutstandingAmount(@AssignmentID)
        THROW 50032, 'Payment is more than the outstanding amount.', 1;
    INSERT INTO Payment (AssignmentID, Amount, PaymentDate, PaymentMethod, PaymentStatus)
    VALUES (@AssignmentID, @Amount, CAST(GETDATE() AS DATE), @Method, @Status);
END
GO

CREATE PROCEDURE sp_FindFreelancersBySkill
    @SkillName VARCHAR(60), @MinLevel VARCHAR(15) = 'Beginner'
AS
BEGIN
    SET NOCOUNT ON;
    SELECT t.FreelancerID, t.FreelancerName, t.Country, t.ProficiencyLevel,
           t.YearsExperience, t.HourlyRate,
           dbo.fn_FreelancerAvgRating(t.FreelancerID) AS AvgRating
    FROM AISkill s
    CROSS APPLY dbo.fn_FreelancersWithSkill(s.SkillID, @MinLevel) t
    WHERE s.SkillName = @SkillName
    ORDER BY t.YearsExperience DESC, AvgRating DESC;
END
GO

CREATE PROCEDURE sp_PaymentRevenueReport
    @FromDate DATE, @ToDate DATE
AS
BEGIN
    SET NOCOUNT ON;
    SELECT YEAR(PaymentDate) AS PayYear, MONTH(PaymentDate) AS PayMonth,
           COUNT(*) AS NumberOfPayments,
           SUM(Amount) AS TotalPaid,
           dbo.fn_PlatformFee(SUM(Amount)) AS PlatformRevenue
    FROM Payment
    WHERE PaymentStatus = 'Completed' AND PaymentDate BETWEEN @FromDate AND @ToDate
    GROUP BY YEAR(PaymentDate), MONTH(PaymentDate)
    ORDER BY PayYear, PayMonth;
END
GO

CREATE PROCEDURE sp_FreelancerReport
    @FreelancerID INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT * FROM vw_FreelancerProjectSummary WHERE FreelancerID = @FreelancerID;
    SELECT pr.Title, a.Status, a.AgreedAmount, dbo.fn_OutstandingAmount(a.AssignmentID) AS Outstanding
    FROM Assignment a
    JOIN Proposal p ON p.ProposalID = a.ProposalID
    JOIN Project pr ON pr.ProjectID = p.ProjectID
    WHERE p.FreelancerID = @FreelancerID;
END
GO

CREATE PROCEDURE sp_WithdrawProposal
    @ProposalID INT, @FreelancerID INT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM Proposal WHERE ProposalID=@ProposalID AND FreelancerID=@FreelancerID)
        THROW 50041, 'Proposal not found for this freelancer.', 1;
    IF NOT EXISTS (SELECT 1 FROM Proposal WHERE ProposalID=@ProposalID AND Status='Pending')
        THROW 50042, 'Only pending proposals can be withdrawn.', 1;
    UPDATE Proposal SET Status = 'Withdrawn' WHERE ProposalID = @ProposalID;
END
GO

CREATE PROCEDURE sp_RejectProposal
    @ProposalID INT, @ClientID INT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM Proposal p JOIN Project pr ON pr.ProjectID = p.ProjectID
                   WHERE p.ProposalID=@ProposalID AND pr.ClientID=@ClientID)
        THROW 50051, 'Proposal not found for this client.', 1;
    IF NOT EXISTS (SELECT 1 FROM Proposal WHERE ProposalID=@ProposalID AND Status='Pending')
        THROW 50052, 'Only pending proposals can be rejected.', 1;
    UPDATE Proposal SET Status = 'Rejected' WHERE ProposalID = @ProposalID;
END
GO

CREATE PROCEDURE sp_CancelProject
    @ProjectID INT, @ClientID INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @Status VARCHAR(15), @Owner INT;
    SELECT @Status = Status, @Owner = ClientID FROM Project WHERE ProjectID = @ProjectID;
    IF @Owner IS NULL
        THROW 50061, 'Project not found.', 1;
    IF @ClientID IS NOT NULL AND @ClientID <> @Owner
        THROW 50062, 'You can only cancel your own projects.', 1;
    IF @Status IN ('Completed','Cancelled')
        THROW 50063, 'A completed or cancelled project cannot be cancelled.', 1;

    BEGIN TRANSACTION;
        UPDATE a
        SET a.Status = 'Cancelled',
            a.EndDate = CASE WHEN a.StartDate > CAST(GETDATE() AS DATE) THEN a.StartDate
                             ELSE CAST(GETDATE() AS DATE) END
        FROM Assignment a
        JOIN Proposal p ON p.ProposalID = a.ProposalID
        WHERE p.ProjectID = @ProjectID AND a.Status IN ('In Progress','Delivered');

        UPDATE Proposal SET Status = 'Rejected'
        WHERE ProjectID = @ProjectID AND Status = 'Pending';

        UPDATE Project SET Status = 'Cancelled' WHERE ProjectID = @ProjectID;
    COMMIT TRANSACTION;
END
GO

CREATE PROCEDURE sp_UpdateAssignmentStatus
    @AssignmentID INT, @NewStatus VARCHAR(15)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Old VARCHAR(15);
    SELECT @Old = Status FROM Assignment WHERE AssignmentID = @AssignmentID;
    IF @Old IS NULL
        THROW 50071, 'Assignment not found.', 1;
    IF @NewStatus NOT IN ('Completed','Cancelled')
        THROW 50072, 'The new status must be Completed or Cancelled.', 1;
    IF @NewStatus='Completed' AND @Old <> 'Delivered'
        THROW 50074, 'The client can approve only work that has been delivered.', 1;
    IF @NewStatus='Cancelled' AND @Old NOT IN ('In Progress','Delivered')
        THROW 50073, 'Only an active or delivered assignment can be cancelled.', 1;
    UPDATE Assignment
    SET Status = @NewStatus,
        EndDate = CASE WHEN StartDate > CAST(GETDATE() AS DATE) THEN StartDate
                       ELSE CAST(GETDATE() AS DATE) END
    WHERE AssignmentID = @AssignmentID;
END
GO

CREATE PROCEDURE sp_AddReview
    @AssignmentID INT, @ReviewerType VARCHAR(10), @Rating INT, @Comment VARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM Assignment WHERE AssignmentID = @AssignmentID)
        THROW 50081, 'Assignment not found.', 1;
    IF (SELECT Status FROM Assignment WHERE AssignmentID = @AssignmentID) <> 'Completed'
        THROW 50083, 'A review can only be added after the assignment is completed.', 1;
    IF EXISTS (SELECT 1 FROM Review WHERE AssignmentID = @AssignmentID AND ReviewerType = @ReviewerType)
        THROW 50082, 'This review has already been given.', 1;
    INSERT INTO Review (AssignmentID, ReviewerType, Rating, Comment, ReviewDate)
    VALUES (@AssignmentID, @ReviewerType, @Rating, @Comment, CAST(GETDATE() AS DATE));
END
GO

CREATE PROCEDURE sp_UpdatePaymentStatus
    @PaymentID INT, @NewStatus VARCHAR(15)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Old VARCHAR(15), @Amount DECIMAL(10,2), @Assignment INT;
    SELECT @Old = PaymentStatus, @Amount = Amount, @Assignment = AssignmentID
    FROM Payment WHERE PaymentID = @PaymentID;
    IF @Old IS NULL
        THROW 50091, 'Payment not found.', 1;
    IF NOT ((@Old = 'Pending'   AND @NewStatus IN ('Completed','Failed'))
         OR (@Old = 'Completed' AND @NewStatus = 'Refunded'))
        THROW 50092, 'This payment status change is not allowed.', 1;
    IF @NewStatus = 'Completed' AND @Amount > dbo.fn_OutstandingAmount(@Assignment)
        THROW 50093, 'Completing this payment would be more than the agreed amount.', 1;
    UPDATE Payment SET PaymentStatus = @NewStatus WHERE PaymentID = @PaymentID;
END
GO

CREATE PROCEDURE sp_RaiseComplaint
    @AssignmentID INT, @RaisedByType VARCHAR(10), @Subject VARCHAR(100), @Details VARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM Assignment WHERE AssignmentID = @AssignmentID)
        THROW 50101, 'Assignment not found.', 1;
    IF @Subject IS NULL OR LEN(LTRIM(RTRIM(@Subject))) = 0
        THROW 50102, 'Please write a subject for the complaint.', 1;
    INSERT INTO Complaint (AssignmentID, RaisedByType, Subject, Details, Status, CreatedDate)
    VALUES (@AssignmentID, @RaisedByType, @Subject, @Details, 'Open', CAST(GETDATE() AS DATE));
END
GO

CREATE PROCEDURE sp_ResolveComplaint
    @ComplaintID INT, @NewStatus VARCHAR(15), @Resolution VARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Old VARCHAR(15);
    SELECT @Old = Status FROM Complaint WHERE ComplaintID = @ComplaintID;
    IF @Old IS NULL
        THROW 50111, 'Complaint not found.', 1;
    IF @Old = 'Resolved'
        THROW 50112, 'This complaint is already resolved.', 1;
    IF @NewStatus NOT IN ('Under Review','Resolved')
        THROW 50113, 'The new status must be Under Review or Resolved.', 1;
    IF @NewStatus = 'Resolved' AND (@Resolution IS NULL OR LEN(LTRIM(RTRIM(@Resolution))) = 0)
        THROW 50114, 'Please write how the complaint was resolved.', 1;
    UPDATE Complaint
    SET Status = @NewStatus,
        Resolution = ISNULL(@Resolution, Resolution),
        ResolvedDate = CASE WHEN @NewStatus = 'Resolved' THEN CAST(GETDATE() AS DATE) ELSE NULL END
    WHERE ComplaintID = @ComplaintID;
END
GO

CREATE PROCEDURE sp_ClientReport
    @ClientID INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT * FROM vw_ClientProjectSummary WHERE ClientID = @ClientID;
    SELECT pr.Title, pr.Status, pr.Budget, pr.Deadline,
           ISNULL(a.AgreedAmount, 0) AS AgreedAmount,
           ISNULL(dbo.fn_OutstandingAmount(a.AssignmentID), 0) AS Outstanding
    FROM Project pr
    LEFT JOIN Proposal p   ON p.ProjectID = pr.ProjectID
    LEFT JOIN Assignment a ON a.ProposalID = p.ProposalID
    WHERE pr.ClientID = @ClientID;
END
GO

SELECT * FROM vw_FreelancerProjectSummary;
SELECT * FROM vw_ClientProjectSummary;
SELECT * FROM vw_ProjectPaymentSummary;
SELECT * FROM vw_ServiceReport;
SELECT * FROM vw_OpenProjects;
SELECT dbo.fn_PlatformFee(1000) AS Fee, dbo.fn_FreelancerAvgRating(2) AS Rating, dbo.fn_OutstandingAmount(9) AS Outstanding;
EXEC sp_FindFreelancersBySkill @SkillName='Python', @MinLevel='Intermediate';
EXEC sp_PaymentRevenueReport @FromDate='2026-01-01', @ToDate='2026-12-31';
EXEC sp_FreelancerReport @FreelancerID = 2;

SELECT * FROM vw_ProjectStatusSummary;
SELECT * FROM vw_ComplaintOverview;
EXEC sp_ClientReport @ClientID = 1;

GO
CREATE OR ALTER TRIGGER trg_ProjectUpdate_AfterInsert ON ProjectUpdate
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted WHERE UpdateType='Delivery')
    BEGIN
        UPDATE a SET Status='Delivered'
        FROM Assignment a JOIN inserted i ON i.AssignmentID=a.AssignmentID
        WHERE i.UpdateType='Delivery' AND a.Status='In Progress';
    END
END
GO
CREATE OR ALTER FUNCTION dbo.fn_AssignmentProgress(@AssignmentID INT)
RETURNS INT
AS
BEGIN
    DECLARE @Progress INT;
    SELECT TOP 1 @Progress=ProgressPercent
    FROM ProjectUpdate WHERE AssignmentID=@AssignmentID
    ORDER BY CreatedAt DESC, UpdateID DESC;
    RETURN ISNULL(@Progress,0);
END
GO
CREATE OR ALTER VIEW vw_AssignmentTracking
AS
SELECT a.AssignmentID, pr.ProjectID, pr.Title, c.ClientID, c.ClientName,
       f.FreelancerID, f.FirstName+' '+f.LastName AS FreelancerName,
       a.Status AS AssignmentStatus, a.StartDate, a.EndDate,
       dbo.fn_AssignmentProgress(a.AssignmentID) AS ProgressPercent,
       (SELECT COUNT(*) FROM ProjectUpdate pu WHERE pu.AssignmentID=a.AssignmentID) AS UpdateCount,
       (SELECT MAX(CreatedAt) FROM ProjectUpdate pu WHERE pu.AssignmentID=a.AssignmentID) AS LastUpdate
FROM Assignment a JOIN Proposal p ON p.ProposalID=a.ProposalID
JOIN Project pr ON pr.ProjectID=p.ProjectID JOIN Client c ON c.ClientID=pr.ClientID
JOIN Freelancer f ON f.FreelancerID=p.FreelancerID;
GO
CREATE OR ALTER PROCEDURE sp_PostProjectUpdate
    @AssignmentID INT, @ProgressPercent TINYINT, @Message VARCHAR(1000)
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM Assignment WHERE AssignmentID=@AssignmentID AND Status='In Progress')
        THROW 50101, 'Only an in-progress assignment can receive a progress update.', 1;
    IF @ProgressPercent < dbo.fn_AssignmentProgress(@AssignmentID)
        THROW 50102, 'Progress cannot move backwards.', 1;
    INSERT INTO ProjectUpdate (AssignmentID, UpdateType, ProgressPercent, Message)
    VALUES (@AssignmentID,'Progress',@ProgressPercent,@Message);
END
GO
CREATE OR ALTER PROCEDURE sp_DeliverAssignment
    @AssignmentID INT, @Message VARCHAR(1000), @DeliveryURL VARCHAR(500)=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM Assignment WHERE AssignmentID=@AssignmentID AND Status='In Progress')
        THROW 50103, 'Only an in-progress assignment can be delivered.', 1;
    INSERT INTO ProjectUpdate (AssignmentID, UpdateType, ProgressPercent, Message, DeliveryURL)
    VALUES (@AssignmentID,'Delivery',100,@Message,@DeliveryURL);
END
GO
CREATE OR ALTER PROCEDURE sp_RequestChanges
    @AssignmentID INT, @Message VARCHAR(1000)
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM Assignment WHERE AssignmentID=@AssignmentID AND Status='Delivered')
        THROW 50104, 'Only delivered work can be returned for changes.', 1;
    UPDATE Assignment SET Status='In Progress', EndDate=NULL WHERE AssignmentID=@AssignmentID;
    INSERT INTO ProjectUpdate (AssignmentID, UpdateType, ProgressPercent, Message)
    VALUES (@AssignmentID,'Progress',0,@Message);
END
GO
CREATE OR ALTER PROCEDURE sp_SetPassword
    @Role VARCHAR(15), @UserID INT, @PasswordHash VARCHAR(255)
AS
BEGIN
    SET NOCOUNT ON;
    IF @Role='Freelancer' UPDATE Freelancer SET PasswordHash=@PasswordHash WHERE FreelancerID=@UserID;
    ELSE IF @Role='Client' UPDATE Client SET PasswordHash=@PasswordHash WHERE ClientID=@UserID;
    ELSE IF @Role IN ('Admin','Manager') UPDATE Staff SET PasswordHash=@PasswordHash WHERE StaffID=@UserID AND Role=@Role;
    ELSE THROW 50105, 'Unsupported account role.', 1;
    IF @@ROWCOUNT=0 THROW 50106, 'Account not found.', 1;
END
GO
