package com.creatorplatform.unit

import com.creatorplatform.data.model.Content
import com.creatorplatform.data.model.ContentType
import com.creatorplatform.data.model.Purchase
import com.creatorplatform.data.repository.ContentRepository
import com.creatorplatform.data.repository.PaymentRepository
import com.creatorplatform.ui.purchase.PurchaseViewModel
import com.creatorplatform.utils.TestDispatcherRule
import io.mockk.coEvery
import io.mockk.coVerify
import io.mockk.mockk
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.test.runTest
import org.junit.Assert.*
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import java.math.BigDecimal

@ExperimentalCoroutinesApi
class PurchaseViewModelTest {

    @get:Rule
    val testDispatcherRule = TestDispatcherRule()

    private lateinit var viewModel: PurchaseViewModel
    private lateinit var contentRepository: ContentRepository
    private lateinit var paymentRepository: PaymentRepository

    @Before
    fun setup() {
        contentRepository = mockk()
        paymentRepository = mockk()
        viewModel = PurchaseViewModel(contentRepository, paymentRepository)
    }

    @Test
    fun `load content should update state with content details`() = runTest {
        // Arrange
        val contentId = "content-123"
        val content = Content(
            id = contentId,
            title = "Test Content",
            description = "Description",
            price = BigDecimal("99.99"),
            type = ContentType.VIDEO,
            creatorId = "creator-1",
            tenantId = "tenant-1"
        )
        
        coEvery { contentRepository.getContent(contentId) } returns Result.success(content)

        // Act
        viewModel.loadContent(contentId)

        // Assert
        assertEquals(content, viewModel.uiState.value.content)
        assertFalse(viewModel.uiState.value.isLoading)
    }

    @Test
    fun `initiate purchase should call MPesa payment repository`() = runTest {
        // Arrange
        val contentId = "content-123"
        val phoneNumber = "+254712345678"
        val expectedTransactionId = "MPESA-123456"
        
        coEvery { 
            paymentRepository.initiateMpesaPayment(contentId, phoneNumber) 
        } returns Result.success(expectedTransactionId)

        // Act
        viewModel.initiatePurchase(contentId, phoneNumber)

        // Assert
        assertEquals(expectedTransactionId, viewModel.uiState.value.transactionId)
        assertTrue(viewModel.uiState.value.awaitingPaymentConfirmation)
        coVerify { paymentRepository.initiateMpesaPayment(contentId, phoneNumber) }
    }

    @Test
    fun `initiate purchase with invalid phone should return validation error`() = runTest {
        // Arrange
        val contentId = "content-123"
        val invalidPhone = "123" // Invalid format

        // Act
        viewModel.initiatePurchase(contentId, invalidPhone)

        // Assert
        assertTrue(viewModel.uiState.value.isError)
        assertEquals("Invalid phone number format", viewModel.uiState.value.errorMessage)
    }

    @Test
    fun `check payment status should poll until confirmed`() = runTest {
        // Arrange
        val transactionId = "MPESA-123456"
        
        coEvery { paymentRepository.checkPaymentStatus(transactionId) } returnsMany listOf(
            Result.success(PaymentStatus.PENDING),
            Result.success(PaymentStatus.PENDING),
            Result.success(PaymentStatus.COMPLETED)
        )

        // Act
        viewModel.checkPaymentStatus(transactionId)

        // Assert
        assertTrue(viewModel.uiState.value.paymentCompleted)
        assertFalse(viewModel.uiState.value.awaitingPaymentConfirmation)
    }

    @Test
    fun `payment timeout should show error after max retries`() = runTest {
        // Arrange
        val transactionId = "MPESA-123456"
        
        coEvery { paymentRepository.checkPaymentStatus(transactionId) } returns 
            Result.success(PaymentStatus.PENDING)

        // Act
        viewModel.checkPaymentStatus(transactionId, maxRetries = 3)

        // Assert
        assertTrue(viewModel.uiState.value.isError)
        assertEquals("Payment confirmation timeout", viewModel.uiState.value.errorMessage)
    }

    @Test
    fun `cancelled payment should update state correctly`() = runTest {
        // Arrange
        val transactionId = "MPESA-123456"
        
        coEvery { paymentRepository.checkPaymentStatus(transactionId) } returns 
            Result.success(PaymentStatus.CANCELLED)

        // Act
        viewModel.checkPaymentStatus(transactionId)

        // Assert
        assertTrue(viewModel.uiState.value.isError)
        assertEquals("Payment was cancelled", viewModel.uiState.value.errorMessage)
        assertFalse(viewModel.uiState.value.awaitingPaymentConfirmation)
    }

    @Test
    fun `insufficient balance should show specific error`() = runTest {
        // Arrange
        val contentId = "content-123"
        val phoneNumber = "+254712345678"
        
        coEvery { 
            paymentRepository.initiateMpesaPayment(contentId, phoneNumber) 
        } returns Result.failure(InsufficientBalanceException())

        // Act
        viewModel.initiatePurchase(contentId, phoneNumber)

        // Assert
        assertTrue(viewModel.uiState.value.isError)
        assertEquals("Insufficient balance. Please top up your MPesa account.", 
            viewModel.uiState.value.errorMessage)
    }

    @Test
    fun `load purchase history should display user's purchases`() = runTest {
        // Arrange
        val purchases = listOf(
            Purchase(id = "1", contentId = "c1", userId = "u1", amount = BigDecimal("50.00")),
            Purchase(id = "2", contentId = "c2", userId = "u1", amount = BigDecimal("75.00"))
        )
        
        coEvery { paymentRepository.getPurchaseHistory() } returns flowOf(purchases)

        // Act
        viewModel.loadPurchaseHistory()

        // Assert
        assertEquals(2, viewModel.uiState.value.purchases.size)
    }

    @Test
    fun `tenant isolation - cannot purchase content from different tenant`() = runTest {
        // Arrange
        val contentId = "content-123"
        val phoneNumber = "+254712345678"
        val userTenantId = "tenant-1"
        val contentTenantId = "tenant-2"
        
        coEvery { paymentRepository.getCurrentTenantId() } returns userTenantId
        coEvery { contentRepository.getContentTenantId(contentId) } returns contentTenantId

        // Act
        viewModel.initiatePurchase(contentId, phoneNumber)

        // Assert
        assertTrue(viewModel.uiState.value.isError)
        assertEquals("Content not available in your tenant", viewModel.uiState.value.errorMessage)
    }

    @Test
    fun `retry payment should reset error state and retry`() = runTest {
        // Arrange
        val contentId = "content-123"
        val phoneNumber = "+254712345678"
        
        coEvery { 
            paymentRepository.initiateMpesaPayment(contentId, phoneNumber) 
        } returns Result.success("MPESA-789")

        // First attempt fails
        viewModel.initiatePurchase(contentId, "invalid")
        assertTrue(viewModel.uiState.value.isError)

        // Act - Retry
        viewModel.retryPayment(contentId, phoneNumber)

        // Assert
        assertFalse(viewModel.uiState.value.isError)
        coVerify(exactly = 1) { paymentRepository.initiateMpesaPayment(contentId, phoneNumber) }
    }

    enum class PaymentStatus {
        PENDING, COMPLETED, CANCELLED, FAILED
    }
    
    class InsufficientBalanceException : Exception()
}
