require "../spec_helper"

private def release_records(*tag_names : String) : Array(ReleaseRecord)
  tag_names.map do |tag_name|
    ReleaseRecord.new(
      project: "Amber Framework",
      repository: "amberframework/amber",
      tag_name: tag_name,
      name: tag_name,
      published_at: "2026-12-22T20:43:00Z",
      published_on: "December 22, 2026",
      prerelease: true,
      url: "https://github.com/amberframework/amber/releases/tag/#{tag_name}",
      body: "",
    )
  end.to_a
end

describe ReleaseCatalog do
  it "publishes dated framework and CLI releases from the checked-in snapshot" do
    snapshot = ReleaseCatalog.load

    snapshot.releases.should_not be_empty
    ReleaseCatalog.find(snapshot, "amberframework/amber", "v1.5.0").should_not be_nil
    ReleaseCatalog.find(snapshot, "amberframework/amber", "v2.0.0-beta.2").should_not be_nil
    ReleaseCatalog.find(snapshot, "amberframework/amber_cli", "v2.0.3").should_not be_nil

    snapshot.releases.each do |release|
      release.published_on.should_not be_empty
      release.url.should start_with("https://github.com/amberframework/")
    end
  end

  describe ".version_tag?" do
    it "accepts v, three numbers and an optional suffix" do
      ["v0.0.0", "v1.5.0", "v2.0.0-a", "v2.0.0-beta.24", "v2.0.0-RC.1", "v2.0.0-rc-1.x"].each do |tag_name|
        ReleaseCatalog.version_tag?(tag_name).should be_true
      end
      ReleaseCatalog.load.releases.each { |release| ReleaseCatalog.version_tag?(release.tag_name).should be_true }
    end

    it "refuses every other tag" do
      ["", "v2.0", "v2.0.0.1", "2.0.0", "V2.0.0", "v2.0.0-", "v2.0.0-.1", "v2.0.0-beta.", "v2.0.0-beta..1", "v2.0.0-beta_1", "benchmark-data-round28", "xv2.0.0", "v2.0.0\n"].each do |tag_name|
        ReleaseCatalog.version_tag?(tag_name).should be_false
      end
    end
  end

  describe ".first_versions" do
    pages = [
      release_records("benchmark-data-round28", "v2.0.0-beta.24", "v2.0.0-beta.23"),
      release_records("more-data"),
      release_records("v2.0.0-beta.22", "v2.0.0-beta.21"),
    ]

    it "fills the limit from later pages and leaves the surplus version out" do
      requested = [] of UInt16
      versions = ReleaseCatalog.first_versions(3_u8) do |page|
        requested << page
        pages[page - 1]?
      end

      versions.map(&.tag_name).should eq(["v2.0.0-beta.24", "v2.0.0-beta.23", "v2.0.0-beta.22"])
      requested.should eq([1, 2, 3])
    end

    it "asks for no further page once the limit is met" do
      requested = [] of UInt16
      versions = ReleaseCatalog.first_versions(2_u8) do |page|
        requested << page
        pages[page - 1]?
      end

      versions.map(&.tag_name).should eq(["v2.0.0-beta.24", "v2.0.0-beta.23"])
      requested.should eq([1])
    end

    it "returns what there is when the feed ends early" do
      versions = ReleaseCatalog.first_versions(5_u8) { |page| pages[page - 1]? }

      versions.map(&.tag_name).should eq(["v2.0.0-beta.24", "v2.0.0-beta.23", "v2.0.0-beta.22", "v2.0.0-beta.21"])
      ReleaseCatalog.first_versions(5_u8) { nil }.should be_empty
    end
  end

  it "defaults to V2 while preserving the dated, deprecated 1.x choices" do
    DocVersionConfig.reload

    DocVersionConfig.default.id.should eq("v2")
    DocVersionConfig.find("v2").try(&.release_date).should eq("2026-08-13")
    DocVersionConfig.find("v1.5").try(&.release_date).should eq("2026-08-01")
    DocVersionConfig.find("v1.5").try(&.deprecated?).should be_true
    DocVersionConfig.find("v1.4.1").try(&.deprecated?).should be_true
    DocsScanner.find_page("v1.5", "guides/installation").try(&.content).to_s.should contain("git checkout v1.5.0")
    DocsScanner.find_page("v1.5", "getting-started").try(&.content).to_s.should contain("published August 1, 2026")
  end
end
