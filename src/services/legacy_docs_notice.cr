require "../models/doc_version"
require "./docs_scanner"

# The deprecation notice shown at the top of every Amber 1.x documentation
# page. It points readers at the same topic in the V2 docs when V2 has it
# (directly, through inheritance, or through a recorded replacement) and at
# the V2 docs home otherwise.
struct LegacyDocsNotice
  V2_VERSION_ID          = "v2"
  V2_DOCS_HOME_PATH      = "/docs/#{V2_VERSION_ID}"
  V2_INSTALLATION_PATH   = "/docs/#{V2_VERSION_ID}/getting-started/installation"
  V2_MIGRATION_GUIDE_URL = "https://github.com/amberframework/amber/blob/v2-dev/docs/migration-guide.md"

  getter version : DocVersion
  getter page_path : String

  def initialize(@version : DocVersion, page_path : String)
    @page_path = page_path.strip('/')
  end

  # The notice for the requested version, or nil when the version is not 1.x.
  def self.for(version : DocVersion?, page_path : String) : LegacyDocsNotice?
    return nil unless version
    return nil unless version.legacy_v1?

    new(version, page_path)
  end

  # Where "Read this page in the V2 docs" leads.
  def v2_page_url : String
    return V2_DOCS_HOME_PATH if page_path.empty?

    if DocsScanner.find_page(V2_VERSION_ID, page_path)
      "#{V2_DOCS_HOME_PATH}/#{page_path}"
    elsif replacement = v2_replacement_path
      "#{V2_DOCS_HOME_PATH}/#{replacement}"
    else
      V2_DOCS_HOME_PATH
    end
  end

  def v2_installation_url : String
    V2_INSTALLATION_PATH
  end

  def v2_migration_guide_url : String
    V2_MIGRATION_GUIDE_URL
  end

  private def v2_replacement_path : String?
    DocsScanner.replacement_path(V2_VERSION_ID, "#{page_path}.md") ||
      DocsScanner.replacement_path(V2_VERSION_ID, "#{page_path}/index.md")
  end
end
