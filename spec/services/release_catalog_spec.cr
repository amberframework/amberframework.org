require "../spec_helper"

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

  it "lists only tags that name a version" do
    ["v2.0.0", "v2.0.0-beta.24", "v1.5.0", "v0.0.1-rc1"].each do |tag_name|
      ReleaseCatalog.version_tag?(tag_name).should be_true
    end
    ["", "v2.0", "v2.0.0.1", "2.0.0", "v2.0.0-", "benchmark-data-round28", "xv2.0.0", "v2.0.0\n"].each do |tag_name|
      ReleaseCatalog.version_tag?(tag_name).should be_false
    end
    ReleaseCatalog.load.releases.each { |release| ReleaseCatalog.version_tag?(release.tag_name).should be_true }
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
