package com.creatorplatform.utils

import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestCoroutineDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import org.junit.rules.TestRule
import org.junit.runner.Description
import org.junit.runners.model.Statement

class TestDispatcherRule(
    private val dispatcher: TestCoroutineDispatcher = StandardTestDispatcher()
) : TestRule {
    
    val testDispatcher: CoroutineDispatcher = dispatcher
    
    override fun apply(base: Statement, description: Description): Statement {
        return object : Statement() {
            override fun evaluate() {
                Dispatchers.setMain(dispatcher)
                try {
                    base.evaluate()
                } finally {
                    Dispatchers.resetMain()
                }
            }
        }
    }
}

class InstantExecutorRule : TestRule {
    override fun apply(base: Statement, description: Description): Statement {
        return object : Statement() {
            override fun evaluate() {
                androidx.arch.core.executor.ArchTaskExecutor.getInstance()
                    .setDelegate(object : androidx.arch.core.executor.TaskExecutor() {
                        override fun executeOnDiskIO(runnable: Runnable) {
                            runnable.run()
                        }
                        override fun postToMainThread(runnable: Runnable) {
                            runnable.run()
                        }
                        override fun isMainThread(): Boolean = true
                    })
                try {
                    base.evaluate()
                } finally {
                    androidx.arch.core.executor.ArchTaskExecutor.getInstance()
                        .setDelegate(null)
                }
            }
        }
    }
}
