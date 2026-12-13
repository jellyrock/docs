import fs from 'node:fs';
import path from 'node:path';
import { execSync } from 'node:child_process';

const REPO_URL = 'https://github.com/jellyrock/shared-ui.git';

// Pinned shared-ui release for reproducible CI/prod builds. Each shared-ui release
// bumps it through .github/workflows/shared-ui-bump.yml (README: shared-ui updates);
// Renovate (renovate.json customManager) is the fallback.
// renovate: datasource=github-tags depName=jellyrock/shared-ui
const SHARED_UI_REF = 'v1.2.1';

/**
 * Copy or symlink the JellyRock shared-ui (header, footer, tokens, nav data, and
 * the shared browser-test code in testing/) into the current project's
 * src/shared-ui/ directory at build time.
 *
 * - Local dev: symlinks to ../../shared-ui (sibling of docs/)
 * - CI: clones from GitHub
 *
 * SHARED_UI_FROM_RELEASE=1 skips the sibling so a local build uses the pinned
 * release, as CI does (scripts/shared-ui-bump.sh).
 */
export async function fetchSharedUi() {
	const projectRoot = path.resolve(process.cwd());
	const destDir = path.join(projectRoot, 'src/shared-ui');
	const cloneDir = path.resolve(projectRoot, '..', '.shared-ui-repo');

	// Check for sibling of docs/ (i.e. ../../shared-ui from user-docs/dev-docs)
	const sibling = path.resolve(projectRoot, '..', '..', 'shared-ui');
	const hasSibling = process.env.SHARED_UI_FROM_RELEASE !== '1' && fs.existsSync(path.join(sibling, 'nav.ts'));

	if (hasSibling) {
		const isSymlink = fs.existsSync(destDir) && fs.lstatSync(destDir).isSymbolicLink();
		const pointsCorrectly = isSymlink && fs.readlinkSync(destDir) === sibling;
		if (pointsCorrectly) return;

		if (fs.existsSync(destDir)) {
			fs.rmSync(destDir, { recursive: true, force: true });
		}
		fs.symlinkSync(sibling, destDir, 'dir');
		console.log(`Linked src/shared-ui → ${sibling} (dev mode)`);
		return;
	}

	// A leftover symlink to a sibling checkout is not a release copy.
	if (fs.lstatSync(destDir, { throwIfNoEntry: false })?.isSymbolicLink()) {
		fs.unlinkSync(destDir);
	}

	// A copy from before testing/ existed counts as missing, so the browser tests never
	// run against one without it.
	const toCopy = ['nav.ts', 'tokens.css', 'components', 'testing'];
	if (toCopy.every((name) => fs.existsSync(path.join(destDir, name)))) {
		return;
	}

	console.log('Fetching shared-ui from GitHub...');
	if (!fs.existsSync(cloneDir)) {
		execSync(`git clone --branch ${SHARED_UI_REF} --depth 1 ${REPO_URL} ${cloneDir}`, { stdio: 'inherit' });
	}

	fs.rmSync(destDir, { recursive: true, force: true });
	fs.mkdirSync(destDir, { recursive: true });
	for (const name of toCopy) {
		const src = path.join(cloneDir, name);
		const dest = path.join(destDir, name);
		if (fs.existsSync(src)) {
			fs.cpSync(src, dest, { recursive: true });
		}
	}

	fs.rmSync(cloneDir, { recursive: true, force: true });
	console.log('shared-ui ready.');
}
