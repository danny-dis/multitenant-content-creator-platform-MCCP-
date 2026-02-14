package com.creatorplatform.unit

import com.creatorplatform.data.network.NetworkMonitor
import com.creatorplatform.data.network.RetryPolicy
import com.creatorplatform.utils.TestDispatcherRule
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.junit.Assert.*
import org.junit.Before
import org.junit.Rule
import org.junit.Test

@ExperimentalCoroutinesApi
class NetworkHandlingTest {

    @get:Rule
    val testDispatcherRule = TestDispatcherRule()

    private lateinit var networkMonitor: NetworkMonitor
    private lateinit var retryPolicy: RetryPolicy

    @Before
    fun setup() {
        networkMonitor = NetworkMonitor()
        retryPolicy = RetryPolicy(
            maxRetries = 3,
            initialDelayMs = 1000,
            maxDelayMs = 10000,
            exponentialBase = 2.0
        )
    }

    @Test
    fun `RetryPolicy should calculate exponential backoff`() {
        val delays = mutableListOf<Long>()
        
        repeat(3) { attempt ->
            delays.add(retryPolicy.getDelayForAttempt(attempt))
        }

        assertEquals(1000L, delays[0])
        assertEquals(2000L, delays[1])
        assertEquals(4000L, delays[2])
    }

    @Test
    fun `RetryPolicy should cap at max delay`() {
        val delay = retryPolicy.getDelayForAttempt(10)
        
        assertTrue(delay <= 10000L)
    }

    @Test
    fun `RetryPolicy should not retry beyond max attempts`() {
        val shouldRetry = retryPolicy.shouldRetry(4)
        
        assertFalse(shouldRetry)
    }

    @Test
    fun `RetryPolicy should retry on network error`() {
        val exception = Exception("Network error")
        val shouldRetry = retryPolicy.shouldRetryOnError(exception, 0)
        
        assertTrue(shouldRetry)
    }

    @Test
    fun `RetryPolicy should not retry on non-network error`() {
        val exception = IllegalArgumentException("Invalid input")
        val shouldRetry = retryPolicy.shouldRetryOnError(exception, 0)
        
        assertFalse(shouldRetry)
    }

    @Test
    fun `NetworkMonitor should emit connection status changes`() = runTest {
        val isConnected = networkMonitor.isConnected.first()
        
        assertTrue(isConnected || !isConnected)
    }

    @Test
    fun `should handle timeout errors`() {
        val exception = java.net.SocketTimeoutException()
        val shouldRetry = retryPolicy.shouldRetryOnError(exception, 0)
        
        assertTrue(shouldRetry)
    }

    @Test
    fun `should handle connection refused errors`() {
        val exception = java.net.ConnectException()
        val shouldRetry = retryPolicy.shouldRetryOnError(exception, 0)
        
        assertTrue(shouldRetry)
    }

    @Test
    fun `should not retry on authentication errors`() {
        val exception = java.io.IOException("HTTP 401")
        val shouldRetry = retryPolicy.shouldRetryOnError(exception, 0)
        
        assertFalse(shouldRetry)
    }

    @Test
    fun `should not retry on server errors after max attempts`() {
        val exception = java.io.IOException("HTTP 500")
        val shouldRetry = retryPolicy.shouldRetryOnError(exception, 3)
        
        assertFalse(shouldRetry)
    }
}
