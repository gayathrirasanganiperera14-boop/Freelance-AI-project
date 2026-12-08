USE FreelanceAI;
GO

EXEC sp_AssignFreelancer @ProposalID = 20, @StartDate = '2026-11-29';
SELECT ProjectID, Status FROM Project WHERE ProjectID = 11;
SELECT ProposalID, ProjectID, Status FROM Proposal WHERE ProjectID = 11;
GO

INSERT INTO Payment (AssignmentID, Amount, PaymentMethod, PaymentStatus) VALUES (1, 100, 'Card', 'Completed');
GO

INSERT INTO Review (AssignmentID, ReviewerType, Rating) VALUES (9, 'Client', 5);
GO

EXEC sp_WithdrawProposal @ProposalID = 21, @FreelancerID = 9;
GO
EXEC sp_RejectProposal @ProposalID = 20, @ClientID = 1;
GO
EXEC sp_CancelProject @ProjectID = 12, @ClientID = 5;
GO
EXEC sp_RaiseComplaint @AssignmentID = 9, @RaisedByType = 'Client', @Subject = 'Test complaint';
GO
EXEC sp_ResolveComplaint @ComplaintID = 5, @NewStatus = 'Resolved', @Resolution = 'Documentation sent.';
GO
EXEC sp_UpdatePaymentStatus @PaymentID = 16, @NewStatus = 'Completed';
GO
