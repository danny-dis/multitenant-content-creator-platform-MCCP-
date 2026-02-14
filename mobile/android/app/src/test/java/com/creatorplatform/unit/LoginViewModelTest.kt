package com.creatorplatform.unit

import com.creatorplatform.data.model.User
import com.creatorplatform.data.repository.AuthRepository
import com.creatorplatform.ui.auth.LoginViewModel
import com.creatorplatform.utils.TestDispatcherRule
import io.mockk.coEvery
import io.mockk.coVerify
import io.mockk.mockk
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.runTest
import org.junit.Assert.*
import org.junit.Before
import org.junit.Rule
import org.junit.Test

@ExperimentalCoroutinesApi
class LoginViewModelTest {

    @get:Rule
    val testDispatcherRule = TestDispatcherRule()

    private lateinit var viewModel: LoginViewModel
    private lateinit var authRepository: AuthRepository

    @Before
    fun setup() {
        authRepository = mockk()
        viewModel = LoginViewModel(authRepository)
    }

    @Test
    fun `login with email should update state to success when repository returns user`() = runTest {
        // Arrange
        val email = "test@example.com"
        val password = "password123"
        val expectedUser = User(id = "1", email = email, tenantId = "tenant-1")
        
        coEvery { authRepository.loginWithEmail(email, password) } returns Result.success(expectedUser)

        // Act
        viewModel.loginWithEmail(email, password)

        // Assert
        assertTrue(viewModel.uiState.value.isSuccess)
        assertEquals(expectedUser, viewModel.uiState.value.user)
        coVerify { authRepository.loginWithEmail(email, password) }
    }

    @Test
    fun `login with email should update state to error when repository fails`() = runTest {
        // Arrange
        val email = "test@example.com"
        val password = "wrongpassword"
        val errorMessage = "Invalid credentials"
        
        coEvery { authRepository.loginWithEmail(email, password) } returns 
            Result.failure(Exception(errorMessage))

        // Act
        viewModel.loginWithEmail(email, password)

        // Assert
        assertTrue(viewModel.uiState.value.isError)
        assertEquals(errorMessage, viewModel.uiState.value.errorMessage)
    }

    @Test
    fun `login with Google should update state to loading then success`() = runTest {
        // Arrange
        val idToken = "google_id_token"
        val expectedUser = User(id = "2", email = "google@test.com", tenantId = "tenant-1")
        
        coEvery { authRepository.loginWithGoogle(idToken) } returns Result.success(expectedUser)

        // Act
        viewModel.loginWithGoogle(idToken)

        // Assert
        assertFalse(viewModel.uiState.value.isLoading)
        assertTrue(viewModel.uiState.value.isSuccess)
    }

    @Test
    fun `request OTP should call repository and update state`() = runTest {
        // Arrange
        val phoneNumber = "+254712345678"
        
        coEvery { authRepository.requestOtp(phoneNumber) } returns Result.success(Unit)

        // Act
        viewModel.requestOtp(phoneNumber)

        // Assert
        assertTrue(viewModel.uiState.value.otpSent)
        coVerify { authRepository.requestOtp(phoneNumber) }
    }

    @Test
    fun `verify OTP should authenticate user when code is valid`() = runTest {
        // Arrange
        val phoneNumber = "+254712345678"
        val otp = "123456"
        val expectedUser = User(id = "3", phoneNumber = phoneNumber, tenantId = "tenant-1")
        
        coEvery { authRepository.verifyOtp(phoneNumber, otp) } returns Result.success(expectedUser)

        // Act
        viewModel.verifyOtp(phoneNumber, otp)

        // Assert
        assertTrue(viewModel.uiState.value.isSuccess)
        assertEquals(expectedUser, viewModel.uiState.value.user)
    }

    @Test
    fun `validate email should return false for invalid format`() {
        // Arrange
        val invalidEmails = listOf(
            "invalid",
            "@example.com",
            "test@",
            "test@.com",
            ""
        )

        // Act & Assert
        invalidEmails.forEach { email ->
            assertFalse("Expected $email to be invalid", viewModel.isValidEmail(email))
        }
    }

    @Test
    fun `validate email should return true for valid format`() {
        // Arrange
        val validEmails = listOf(
            "test@example.com",
            "user.name@domain.co.ke",
            "user+tag@example.org"
        )

        // Act & Assert
        validEmails.forEach { email ->
            assertTrue("Expected $email to be valid", viewModel.isValidEmail(email))
        }
    }

    @Test
    fun `logout should clear user session`() = runTest {
        // Arrange
        coEvery { authRepository.logout() } returns Result.success(Unit)

        // Act
        viewModel.logout()

        // Assert
        assertNull(viewModel.uiState.value.user)
        assertFalse(viewModel.uiState.value.isSuccess)
        coVerify { authRepository.logout() }
    }

    @Test
    fun `tenant isolation - user should only access their tenant data`() = runTest {
        // Arrange
        val tenantId = "tenant-1"
        val user = User(id = "1", email = "test@example.com", tenantId = tenantId)
        
        coEvery { authRepository.getCurrentUser() } returns user
        coEvery { authRepository.switchTenant(any()) } returns Result.success(Unit)

        // Act - Try to switch to different tenant
        val result = viewModel.switchTenant("tenant-2")

        // Assert
        assertTrue(result.isFailure)
    }
}
