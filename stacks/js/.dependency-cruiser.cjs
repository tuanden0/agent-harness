// Feature boundaries (AGENTS.md "Structure" 2) for scripts/check-stack.
// One rule covers every pair of features through group matching ($1), so a new feature needs no edit here.
/** @type {import('dependency-cruiser').IConfiguration} */
module.exports = {
  forbidden: [
    {
      name: "no-cross-feature",
      comment: "A feature never imports another feature; shared code goes in src/internal/.",
      severity: "error",
      from: { path: "^src/features/([^/]+)/" },
      to: { path: "^src/features/([^/]+)/", pathNot: "^src/features/$1/" },
    },
    {
      name: "internal-no-features",
      comment: "src/internal/ is shared by features, so it never imports one.",
      severity: "error",
      from: { path: "^src/internal/" },
      to: { path: "^src/features/" },
    },
    {
      name: "no-unresolvable",
      comment: "An import the cruiser cannot resolve could hide a boundary break.",
      severity: "error",
      from: {},
      to: { couldNotResolve: true },
    },
  ],
  options: {
    doNotFollow: { path: "node_modules" },
    tsConfig: { fileName: "tsconfig.json" },
    // keep type-only imports: they couple features as much as value imports do
    tsPreCompilationDeps: true,
  },
};
