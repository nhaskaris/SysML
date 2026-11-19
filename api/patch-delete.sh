#!/bin/bash
# DELETE /projects/{id} deleted the project but then failed (HTTP 500) while serialising the
# already-deleted entity (lazy "alias" collection -> NullPointerException).
# Answer with a small JSON object instead. Idempotent.
F=/app/app/controllers/ProjectController.java
grep -q 'put("@type", "Project")' "$F" && exit 0
perl -0pi -e 's/(projectService\.deleteById\(id\);\n)\s*return buildResult\(project\.orElse\(null\), request, null\);/$1        if (project.isEmpty()) {\n            return Results.notFound();\n        }\n        return Results.ok(play.libs.Json.newObject().put("\@id", id.toString()).put("\@type", "Project").put("name", project.get().getName())).as("application\/json");/' "$F"
grep -q 'put("@type", "Project")' "$F" && echo "patched delete response" || echo "WARNING: delete patch did not apply"
