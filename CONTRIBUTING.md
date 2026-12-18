# Contributing to Gradim

## Branch purpose and structure

| Branch | Purpose | Base branch |
| --- | --- | --- |
| `main` | Stable application releases | |
| `dev` | Default development branch | |
| `feature/<issue>-<short-name>` | Feature development | `dev` |
| `fix/<issue>-<short-name>` | Bug fixes | `dev` |
| `hotfix/<issue>-<short-name>` | Urgent fixes to a stable release | `main` |

## Workflow

1. Pick up a GitHub issue and assign an owner.
2. Move the issue to **In Progress** on the project board.
3. Switch to your local `dev` branch and update it.
4. Create an issue branch from the updated branch.

   ```bash
   git switch dev
   git pull --ff-only origin dev
   git switch -c feature/7-spodnja-navigacija
   ```

5. Implement the changes in small, focused commits and include the issue number in each commit message.

   ```bash
   git add lib/main.dart
   git commit -m "Add bottom navigation (#7)"
   ```

6. Before opening a PR, merge the latest `dev` into your issue branch if needed. For an open PR, select **Update branch** and then **Update with merge commit** on GitHub when the option is available. The following commands do the same on an issue branch you have already pushed.

   ```bash
   git fetch origin
   git merge origin/dev
   git push
   ```

   For a branch targeting `main`, use `git merge origin/main`. On the first push, use `git push -u` as shown in step 8. **Do not rebase or force-push for routine branch updates.**

7. Format the changed Dart files locally, then run static analysis and tests. The example below covers a change to `lib/main.dart`.

   ```bash
   dart format lib/main.dart
   flutter analyze
   flutter test
   ```

8. Push the issue branch and open a PR targeting `dev` on GitHub. Use the [PR template](.github/pull_request_template.md) and include the issue number in the title, for example `[UI] Bottom navigation (#7)`.

   ```bash
   git push -u origin feature/7-spodnja-navigacija
   ```

9. Add `Closes #<issue>` to the PR description, for example `Closes #7`. Check that the issue appears under **Development**. GitHub closes the linked issue when the PR merges into the default branch, `dev`. [Linking a PR to an issue on GitHub](https://docs.github.com/en/issues/tracking-your-work-with-issues/using-issues/linking-a-pull-request-to-an-issue)
10. Get approval from another team member, wait for CI to pass, and resolve all review conversations.
11. Once all requirements are met, a team member manually squash-merges the PR into `dev`. GitHub automatically deletes the remote `feature/*` branch after the merge succeeds.

## Branch protection

The same access and review requirements apply to `main` and `dev`.

- Direct pushes, force pushes, and deletion are prohibited on protected branches.
- Changes require a PR with at least one approval from another team member.
- Before merging, both required CI checks (`flutter-checks` and `supabase-tests`) must pass and the PR branch must be up to date with its target branch.
- Automatic dismissal of stale approvals is disabled on both `main` and `dev`. Resolve all review conversations before merging.
- After approval, branch updates, simple conflict resolutions, and minor non-functional corrections can proceed without another review. New functionality, critical changes, and conflict resolutions that affect application logic require another review and approval.
- `dev` allows only **Squash merge**. `main` allows only **Merge commit**.
- Manual merging is the default. **Auto-merge** is optional for each PR. When enabled, GitHub merges the PR once all requirements are met.

## GitHub Issues and project board

- Open a new issue using the [Razvojna naloga template](.github/ISSUE_TEMPLATE/task.md). Describe the goal, implementation steps, and verifiable acceptance criteria. Assign an owner and add a milestone when appropriate.
- Use `UI` for user interface work, `BE` for backend work, or `ORG` for organisational work. Assign a low, medium, or high priority.
- In the [PR template](.github/pull_request_template.md), describe the changes, link the issue, add screenshots for interface changes, and complete the checklist.
- The board statuses are **Todo → In Progress → PR → Done**. Open issues are added to the project automatically. Linking an issue to a PR moves it to **PR**, and closing it moves it to **Done**.

## CI

The [Gradim Flutter CI](.github/workflows/flutter-ci.yml) workflow runs on pushes to `main` and `dev` and on PRs targeting either branch. The `flutter-checks` job runs the following steps.

1. `flutter pub get` installs dependencies.
2. `flutter analyze` runs static analysis.
3. `flutter test` runs the application tests.
4. `flutter build apk --debug` builds an APK for testing on Android.
5. GitHub Actions keeps `app-debug.apk` as the `gradim-debug-apk` artifact for 30 days. Download it from the corresponding run in the **Actions** tab.

The `supabase-tests` job starts a local Supabase stack and runs the pgTAP database tests and photo Storage integration tests.

## Releases and hotfixes

1. Open a release PR from `dev` into `main`, for example `Release v0.1.0`.
2. Test the app on a phone, get approval, and wait for CI to pass. Use **Merge commit** to merge the PR.
3. Tag the release commit on `main` with a version such as `v0.1.0`. Create a GitHub release and attach the APK built from that commit.
4. After the release, open a PR from `main` into `dev` when changes need to be synchronised. Use **Squash merge**.

For an urgent fix to a stable release, create a `hotfix/<issue>-<short-name>` branch from the latest `main`. Open a PR targeting `main`, run the same checks, and publish a patch release such as `v0.1.1`.

```bash
git switch main
git pull --ff-only origin main
git switch -c hotfix/23-popravek-prijave
```

After the hotfix release, open a PR from `main` into `dev` to carry the fix into the development branch. Use **Squash merge**.

## Language conventions

- Write GitHub issues and the issue template in Slovenian.
- Derive the Slovenian short name in each issue branch from the corresponding issue title. Use lowercase letters and hyphens, with no diacritics, for example `feature/3-shramba-fotografij`.
- Write PR titles, descriptions, and the PR template in English.
- Write commit messages in English.
- Write new documentation in English. Keep existing Slovenian documentation in Slovenian.
- Use English for source code and technical identifiers.
