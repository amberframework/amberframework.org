class ReleaseRecord
  include JSON::Serializable

  property project : String
  property repository : String
  property tag_name : String
  property name : String
  property published_at : String
  property published_on : String
  property prerelease : Bool
  property url : String
  property body : String

  def initialize(
    @project,
    @repository,
    @tag_name,
    @name,
    @published_at,
    @published_on,
    @prerelease,
    @url,
    @body,
  )
  end
end

class ReleaseSnapshot
  include JSON::Serializable

  property schema_version : Int32
  property synced_at : String
  property releases : Array(ReleaseRecord)

  def initialize(@schema_version, @synced_at, @releases)
  end
end

module ReleaseCatalog
  extend self

  PATH = "config/github_releases.json"

  def load : ReleaseSnapshot
    ReleaseSnapshot.from_json(File.read(PATH))
  rescue ex : File::NotFoundError | JSON::ParseException
    ReleaseSnapshot.new(1, "Unavailable", [] of ReleaseRecord)
  end

  # A published version is tagged `v` and three numbers, with an optional suffix of
  # letters, digits and hyphens in parts joined by dots (`v2.0.0-beta.24`). A
  # repository can also carry releases that only hold files, such as
  # `benchmark-data-round28`; those stay off the release page.
  def version_tag?(tag_name : String) : Bool
    tag_name.matches?(/\Av\d+\.\d+\.\d+(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?\z/)
  end

  # Returns the first *limit* releases with a version tag. The block gives the
  # releases on a page of the feed, counted from 1, or nil after the last page.
  def first_versions(limit : UInt8, & : UInt16 -> Array(ReleaseRecord)?) : Array(ReleaseRecord)
    versions = [] of ReleaseRecord
    page = 1_u16
    while versions.size < limit && (releases = yield page)
      versions.concat(releases.select { |release| version_tag?(release.tag_name) })
      page += 1
    end
    versions.first(limit)
  end

  def for_project(snapshot : ReleaseSnapshot, project : String) : Array(ReleaseRecord)
    snapshot.releases.select { |release| release.project == project }
  end

  def find(snapshot : ReleaseSnapshot, repository : String, tag_name : String) : ReleaseRecord?
    snapshot.releases.find do |release|
      release.repository == repository && release.tag_name == tag_name
    end
  end
end
