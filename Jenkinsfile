// SauceDemo test automation pipeline.
//
// Mirrors the structure of the reference Android pipeline but trimmed for a
// web app: no LambdaTest, no Bitrise app build, no separate data repos.
//
// Requirements on the Jenkins side:
//   - An agent with Ruby + Bundler + Chrome (or Firefox) installed.
//   - Allure Jenkins plugin (for the post-build HTML report).
//   - Slack Notification plugin (optional — set SLACK_CHANNEL='' to skip).
//
// Agent OS: written for a Linux/macOS agent (sh). For a Windows agent,
// replace `sh '...'` with `bat '...'` and use Windows-style env-var syntax.

def reportName = 'SauceDemo Web'

pipeline {
    agent any

    parameters {
        string(
            name: 'TagName',
            defaultValue: '@smoke',
            description: 'Cucumber tag expression. Examples: @smoke, @login and not @wip, @checkout'
        )
        choice(
            name: 'Environment',
            choices: ['test', 'demo'],
            description: 'Which block from config/environments.yml to use'
        )
        choice(
            name: 'Browser',
            choices: ['chrome', 'firefox'],
            description: 'Browser to drive Capybara with'
        )
        booleanParam(
            name: 'Headless',
            defaultValue: true,
            description: 'Run the browser headless (recommended for CI)'
        )
        string(
            name: 'ThreadCount',
            defaultValue: '2',
            description: 'Number of parallel_cucumber workers'
        )
        string(
            name: 'Retry',
            defaultValue: '1',
            description: 'Cucumber --retry value for flaky scenarios'
        )
        booleanParam(
            name: 'RerunFailedOnly',
            defaultValue: false,
            description: 'Skip the main run and only re-execute failed scenarios from the previous build'
        )
        string(
            name: 'SlackChannel',
            defaultValue: '#qa-jenkins',
            description: 'Slack channel for result notifications. Leave empty to skip Slack.'
        )
        gitParameter(
            name: 'BRANCH_TAG',
            type: 'PT_BRANCH',
            defaultValue: 'main',
            selectedValue: 'DEFAULT',
            sortMode: 'DESCENDING_SMART',
            description: 'Branch of the test automation repo to check out'
        )
    }

    environment {
        ENVIRONMENT = "${params.Environment}"
        BROWSER     = "${params.Browser}"
        HEADLESS    = "${params.Headless}"
    }

    stages {
        stage('Notify start') {
            when { expression { params.SlackChannel?.trim() } }
            steps {
                script {
                    slackSend(
                        channel: params.SlackChannel,
                        color:   '#7aabcc',
                        message: ":information_source: ${reportName} started — tags=`${params.TagName}` env=`${params.Environment}` browser=`${params.Browser}` (<${env.JOB_URL}${env.BUILD_NUMBER}|Build link>)"
                    )
                }
            }
        }

        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Install dependencies') {
            steps {
                sh '''
                    bundle config set --local path 'vendor/bundle'
                    bundle install --jobs 4
                '''
            }
        }

        stage('Run tests') {
            steps {
                script {
                    if (params.RerunFailedOnly) {
                        reportName = "${reportName} (Rerun)"
                        sh """
                            ENVIRONMENT=${params.Environment} \
                            BROWSER=${params.Browser} \
                            HEADLESS=${params.Headless} \
                            bundle exec rake run:rerun
                        """
                    } else {
                        sh """
                            ENVIRONMENT=${params.Environment} \
                            BROWSER=${params.Browser} \
                            HEADLESS=${params.Headless} \
                            THREADS=${params.ThreadCount} \
                            TAGS='${params.TagName}' \
                            bundle exec rake run:parallel
                        """
                    }
                }
            }
            post {
                always {
                    // Merge per-worker rerun files so the next build can replay them
                    // with `RerunFailedOnly = true`.
                    sh 'bundle exec rake rerun:merge || true'
                    archiveArtifacts(
                        artifacts: 'rerun_output/**/*, screenshots/**/*',
                        allowEmptyArchive: true
                    )
                }
            }
        }
    }

    post {
        always {
            allure([
                includeProperties: false,
                jdk: '',
                properties: [],
                reportBuildPolicy: 'ALWAYS',
                report:  'allure-report',
                results: [[path: 'output/allure-results']]
            ])
            script {
                // Parse the Allure history JSON for headline numbers.
                env.TOTAL_SCENARIO = '0'
                env.TOTAL_PASSED   = '0'
                env.TOTAL_FAILED   = '0'
                env.SUCCESS_RATE   = '0'
                try {
                    def buildData = sh(
                        returnStdout: true,
                        script: "jq -r '.[] | select(.buildOrder==${env.BUILD_NUMBER})' allure-report/history/history-trend.json"
                    ).trim()
                    if (buildData) {
                        env.TOTAL_SCENARIO = sh(returnStdout: true, script: "echo '${buildData}' | jq -r .data.total").trim()
                        env.TOTAL_PASSED   = sh(returnStdout: true, script: "echo '${buildData}' | jq -r .data.passed").trim()
                        env.TOTAL_FAILED   = sh(returnStdout: true, script: "echo \$((${env.TOTAL_SCENARIO} - ${env.TOTAL_PASSED}))").trim()
                        if (env.TOTAL_SCENARIO != '0') {
                            env.SUCCESS_RATE = sh(returnStdout: true, script: "echo \$(( (${env.TOTAL_PASSED} * 100) / ${env.TOTAL_SCENARIO} ))").trim()
                        }
                    }
                } catch (err) {
                    echo "Could not parse Allure history: ${err.message}"
                }
            }
        }
        success {
            script {
                if (params.SlackChannel?.trim()) {
                    slackSend(
                        channel: params.SlackChannel,
                        color:   '#70FD01',
                        message: ":white_check_mark: ${reportName} — %${env.SUCCESS_RATE} | total ${env.TOTAL_SCENARIO} | passed ${env.TOTAL_PASSED} | failed ${env.TOTAL_FAILED}\n" +
                                 "tags=`${params.TagName}` env=`${params.Environment}` browser=`${params.Browser}`\n" +
                                 "(<${env.JOB_URL}${env.BUILD_NUMBER}/allure|Allure report>)"
                    )
                }
            }
        }
        failure {
            script {
                if (params.SlackChannel?.trim()) {
                    slackSend(
                        channel: params.SlackChannel,
                        color:   '#FF0000',
                        message: ":bangbang: ${reportName} — %${env.SUCCESS_RATE} | total ${env.TOTAL_SCENARIO} | passed ${env.TOTAL_PASSED} | failed ${env.TOTAL_FAILED}\n" +
                                 "tags=`${params.TagName}` env=`${params.Environment}` browser=`${params.Browser}`\n" +
                                 "(<${env.JOB_URL}${env.BUILD_NUMBER}/allure|Allure report>)"
                    )
                }
            }
        }
        aborted {
            script {
                if (params.SlackChannel?.trim()) {
                    slackSend(
                        channel: params.SlackChannel,
                        color:   '#BCBCBC',
                        message: ":interrobang: ${reportName} aborted — env=`${params.Environment}` tags=`${params.TagName}` (<${env.JOB_URL}${env.BUILD_NUMBER}|Build link>)"
                    )
                }
            }
        }
    }
}
