// Copyright 2025 Evan Bergstrom
// SPDX-License-Identifier: Apache-2.0

/** Links shared by every page. Internal paths go through `url()` so they work under the /test base. */

/** Prefix a site path with the base path: url('guide/') → '/test/guide/'. */
export function url(path = ''): string {
  const base = import.meta.env.BASE_URL.replace(/\/$/, '');
  return `${base}/${path.replace(/^\//, '')}`;
}

export const HOMEPAGE = 'https://soliscode.com/';
export const GITHUB = 'https://github.com/soliscode/soliscode-test';
export const ISSUES = `${GITHUB}/issues`;
export const JAVADOC = 'https://soliscode.github.io/soliscode-test/latest/';
export const LICENSE = `${GITHUB}/blob/main/LICENSE.txt`;
