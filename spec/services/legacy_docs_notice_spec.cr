require "../spec_helper"

private def version!(id : String) : DocVersion
  DocVersionConfig.find(id) || raise "Missing documentation version #{id}"
end

describe LegacyDocsNotice do
  it "marks every 1.x documentation set as legacy and V2 as current" do
    DocVersionConfig.reload

    version!("v1.5").legacy_v1?.should be_true
    version!("v1.4.1").legacy_v1?.should be_true
    version!("v2").legacy_v1?.should be_false
  end

  it "shows the notice on 1.x pages, including the version index pages" do
    DocVersionConfig.reload

    LegacyDocsNotice.for(version!("v1.5"), "").should_not be_nil
    LegacyDocsNotice.for(version!("v1.5"), "guides/installation").should_not be_nil
    LegacyDocsNotice.for(version!("v1.4.1"), "").should_not be_nil
    LegacyDocsNotice.for(version!("v1.4.1"), "code-of-conduct").should_not be_nil
  end

  it "never shows the notice on V2 pages, including pages V2 inherits from 1.4.1" do
    DocVersionConfig.reload
    v2 = version!("v2")

    # code-of-conduct.md lives only in the 1.4.1 folder and reaches V2 through inheritance.
    File.exists?("docs/v2/code-of-conduct.md").should be_false
    DocsScanner.find_page("v2", "code-of-conduct").should_not be_nil

    LegacyDocsNotice.for(v2, "").should be_nil
    LegacyDocsNotice.for(v2, "code-of-conduct").should be_nil
    LegacyDocsNotice.for(v2, "getting-started/installation").should be_nil
    LegacyDocsNotice.for(nil, "code-of-conduct").should be_nil
  end

  it "links to the same topic in V2 when V2 has it, directly or by inheritance" do
    DocVersionConfig.reload

    notice = LegacyDocsNotice.new(version!("v1.4.1"), "/code-of-conduct/")
    notice.v2_page_url.should eq("/docs/v2/code-of-conduct")
  end

  it "follows the recorded V2 replacement for a retired 1.x page" do
    DocVersionConfig.reload

    LegacyDocsNotice.new(version!("v1.5"), "guides/installation").v2_page_url
      .should eq("/docs/v2/getting-started/installation")
    LegacyDocsNotice.new(version!("v1.4.1"), "guides/models/granite").v2_page_url
      .should eq("/docs/v2/migration-guide/granite-to-grant")
  end

  it "falls back to the V2 docs home when V2 has no matching page" do
    DocVersionConfig.reload

    LegacyDocsNotice.new(version!("v1.5"), "").v2_page_url.should eq("/docs/v2")
    LegacyDocsNotice.new(version!("v1.5"), "guides/a-page-v2-never-had").v2_page_url.should eq("/docs/v2")
  end

  it "links to the V2 installation guide and the 1.x upgrade guide" do
    DocVersionConfig.reload
    notice = LegacyDocsNotice.new(version!("v1.5"), "")

    notice.v2_installation_url.should eq("/docs/v2/getting-started/installation")
    notice.v2_migration_guide_url.should eq("https://github.com/amberframework/amber/blob/v2-dev/docs/migration-guide.md")
  end
end
