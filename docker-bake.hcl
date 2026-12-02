variable "IMAGE_NAME" {
  default = "sinfallas/base-dotnet"
}

variable "DOTNET_VERSIONS" {
  default = "10,11"
}

variable "LATEST_VERSION" {
  default = "11"
}

variable "BUILD_DATE" {
  default = ""
}

variable "HOST_PLATFORM" {
  default = "linux/amd64"
}

variable "PLATFORMS" {
  default = "linux/arm64,linux/amd64"
}

group "default" {
  targets = ["validate"]
}

target "_common" {
  context    = "."
  dockerfile = "Dockerfile"
  pull       = true
  args = {
    BUILD_DATE = BUILD_DATE != "" ? BUILD_DATE : timestamp()
  }
}

target "validate" {
  inherits = ["_common"]
  name     = "validate-${ver}"
  matrix = {
    ver = split(",", DOTNET_VERSIONS)
  }
  args = {
    DOTNET_VERSION    = ver
    DOTNET_BASE_TAG   = ver == "10" ? "10.0-noble" : "11.0"
    DOTNET_CHANNEL    = ver == "10" ? "LTS" : "STS"
    DOTNET_EF_VERSION = ver == "10" ? "10.0.15" : "11.0.0"
  }
  platforms = [HOST_PLATFORM]
  tags      = ["${IMAGE_NAME}:validate-${ver}"]
  output    = ["type=docker,compression=uncompressed"]
}

target "validate-arm64" {
  inherits  = ["_common"]
  platforms = ["linux/arm64"]
  args = {
    DOTNET_VERSION    = LATEST_VERSION
    DOTNET_BASE_TAG   = LATEST_VERSION == "10" ? "10.0-noble" : "11.0"
    DOTNET_CHANNEL    = LATEST_VERSION == "10" ? "LTS" : "STS"
    DOTNET_EF_VERSION = LATEST_VERSION == "10" ? "10.0.15" : "11.0.0"
  }
  tags   = ["${IMAGE_NAME}:validate-arm64-${LATEST_VERSION}"]
  output = ["type=docker,compression=uncompressed"]
}

target "release" {
  inherits = ["_common"]
  name     = "dotnet-${ver}"
  matrix = {
    ver = split(",", DOTNET_VERSIONS)
  }
  args = {
    DOTNET_VERSION    = ver
    DOTNET_BASE_TAG   = ver == "10" ? "10.0-noble" : "11.0"
    DOTNET_CHANNEL    = ver == "10" ? "LTS" : "STS"
    DOTNET_EF_VERSION = ver == "10" ? "10.0.15" : "11.0.0"
  }
  platforms = split(",", PLATFORMS)
  tags = ver == LATEST_VERSION ? [
    "${IMAGE_NAME}:${ver}",
    "${IMAGE_NAME}:latest",
  ] : [
    "${IMAGE_NAME}:${ver}",
  ]
}
