# shellcheck shell=bash
# template-fill.sh – fill the new-project placeholders with stub values, as guides/new-project.md's Fill step does

# The tested values of the version placeholders; the caller may set its own first.
UV_VERSION="${UV_VERSION:-0.13.10}"
PYTHON_VERSION="${PYTHON_VERSION:-3.15}"
GO_MINOR="${GO_MINOR:-1.27}"
NODE_MAJOR="${NODE_MAJOR:-26}"

# fill writes template $1 to $2, $1 itself included, with every placeholder of the guide's Fill
# step replaced. It prints each placeholder left outside a comment and returns 1 if one is.
fill() {
  local out
  out="$(sed -e 's/<owner>/stub/g; s/<project>/stub/g; s/<name>/stub/g; s/<package>/stub/g' \
    -e 's/<database-name>/stub/g; s/<marker>/integration/g; s/my-project-dev/stub-dev/' \
    -e "s/<go-minor>/$GO_MINOR/g; s/<uv-version>/$UV_VERSION/g" \
    -e "s/<project-python-version>/$PYTHON_VERSION/g; s/<node-major>/$NODE_MAJOR/g" "$1")"
  printf '%s\n' "$out" >"$2"
  ! grep -nH '^[^#]*<[a-z][a-z-]\+>' "$2"
}
