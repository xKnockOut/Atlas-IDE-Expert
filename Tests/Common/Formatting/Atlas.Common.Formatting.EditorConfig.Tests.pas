unit Atlas.Common.Formatting.EditorConfig.Tests;

// TFormatStyles.Resolve: Editor-Optionen als Grundlage, globale Vorgaben aus settings.json darüber, dann
// .editorconfig, ausdrücklich gesetzte Werte aus atlas.json zuoberst. TEditorConfig: Abschnittsmuster mit Pfad
// gelten ab dem Ordner ihrer .editorconfig.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFormatStylesTests = class
  public
    [Test]
    procedure EditorOptionsAreTheBase;
    [Test]
    procedure EditorConfigOverridesEditor;
    [Test]
    procedure ConfiguredKeysOverrideEditorConfig;
    [Test]
    procedure GlobalDefaultsBetweenEditorAndEditorConfig;
    [Test]
    procedure TabWidthCountsOnlyWithoutIndentSize;
  end;

  [TestFixture]
  TEditorConfigSectionTests = class
  public
    /// <summary>APattern passt auf APath (ab dem Ordner der .editorconfig), AExpected sagt, ob.</summary>
    [Test]
    [TestCase('Ordner', 'src/*.pas;/src/Unit1.pas;True', ';')]
    [TestCase('Neben dem Ordner', 'src/*.pas;/Unit1.pas;False', ';')]
    [TestCase('Anderer Ordner', 'src/*.pas;/vendor/Unit1.pas;False', ';')]
    [TestCase('Stern bleibt im Ordner', 'src/*.pas;/src/Sub/Unit1.pas;False', ';')]
    [TestCase('Zwei Sterne gehen tiefer', 'src/**.pas;/src/Sub/Unit1.PAS;True', ';')]
    [TestCase('Ordner an beliebiger Stelle', '**/Tests/*.pas;/A/B/Tests/X.pas;True', ';')]
    [TestCase('Nur neben der Datei', '/*.pas;/Unit1.pas;True', ';')]
    [TestCase('Nur neben der Datei, tiefer', '/*.pas;/src/Unit1.pas;False', ';')]
    [TestCase('Zwei Alternativen', '{src,tests}/**.{pas,dpr};/tests/a/X.dpr;True', ';')]
    [TestCase('Zwei Alternativen, anderer Ordner', '{src,tests}/**.{pas,dpr};/vendor/X.dpr;False', ';')]
    [TestCase('Ohne Pfad gilt der Name', '*.pas;/src/Unit1.pas;True', ';')]
    procedure MatchesPathFromConfigFolder(const APattern, APath: string; AExpected: Boolean);
    /// <summary>Jede .editorconfig zählt den Pfad ab ihrem eigenen Ordner, auch die im Stammordner eines Laufwerks.
    /// </summary>
    [Test]
    procedure EachFileCountsFromItsFolder;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Formatting.EditorConfig;

function Options: TJSONObject;
begin
  Result := TJSONObject.ParseJSONValue('{"tabSize": 4, "insertSpaces": false, "insertFinalNewline": true}') as TJSONObject;
end;

function ReadTabsConfig: TEditorConfigReadFile;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := SameText(AFileName, 'C:\P\.editorconfig');
      AText := 'root = true'#10'[*.pas]'#10'indent_style = space'#10'indent_size = 3';
    end;
end;

{ TFormatStylesTests }

procedure TFormatStylesTests.EditorOptionsAreTheBase;
var
  mJson: TJSONObject;
  mStyle: TFormatStyle;
begin
  mJson := Options;
  try
    mStyle := TFormatStyles.Resolve(mJson, 'C:\P\Unit1.pas', TFormatStyle.Default, nil);
    Assert.AreEqual(4, mStyle.IndentSize);
    Assert.IsTrue(mStyle.UseTabs);
    Assert.IsTrue(mStyle.InsertFinalNewline);
  finally
    mJson.Free;
  end;
end;

procedure TFormatStylesTests.EditorConfigOverridesEditor;
var
  mJson: TJSONObject;
  mStyle: TFormatStyle;
begin
  mJson := Options;
  try
    mStyle := TFormatStyles.Resolve(mJson, 'C:\P\Unit1.pas', TFormatStyle.Default, ReadTabsConfig());
    Assert.AreEqual(3, mStyle.IndentSize);
    Assert.IsFalse(mStyle.UseTabs);
  finally
    mJson.Free;
  end;
end;

procedure TFormatStylesTests.ConfiguredKeysOverrideEditorConfig;
var
  mJson: TJSONObject;
  mConfigured, mStyle: TFormatStyle;
begin
  mConfigured := TFormatStyle.Default;
  mConfigured.IndentSize := 8;
  mConfigured.KeywordCase := TKeywordCase.Upper;
  mConfigured.Given := [TFormatKey.IndentSize];
  mJson := Options;
  try
    mStyle := TFormatStyles.Resolve(mJson, 'C:\P\Unit1.pas', mConfigured, ReadTabsConfig());
    Assert.AreEqual(8, mStyle.IndentSize);
    // Nicht ausdrücklich gesetzt: bleibt beim Wert aus .editorconfig bzw. der Vorgabe.
    Assert.IsFalse(mStyle.UseTabs);
    Assert.AreEqual<TKeywordCase>(TKeywordCase.Preserve, mStyle.KeywordCase);
  finally
    mJson.Free;
  end;
  // Schalter ohne Gegenstück im Editor gelten immer; maxLineLength nur gesetzt vor .editorconfig (#43).
  mConfigured := TFormatStyle.Default;
  mConfigured.Reindent := False;
  mConfigured.BeginPlacement := TBlockPlacement.NewLine;
  mConfigured.AlignComments := True;
  mConfigured.SortUses := True;
  mConfigured.MaxLineLength := 90;
  mStyle := TFormatStyles.Resolve(nil, 'C:\P\Unit1.pas', mConfigured, nil);
  Assert.IsFalse(mStyle.Reindent);
  Assert.AreEqual<TBlockPlacement>(TBlockPlacement.NewLine, mStyle.BeginPlacement);
  Assert.IsTrue(mStyle.AlignComments);
  Assert.IsTrue(mStyle.SortUses);
  Assert.AreEqual(0, mStyle.MaxLineLength);
  mConfigured.Given := [TFormatKey.MaxLineLength];
  mStyle := TFormatStyles.Resolve(nil, 'C:\P\Unit1.pas', mConfigured, nil);
  Assert.AreEqual(90, mStyle.MaxLineLength);
end;

procedure TFormatStylesTests.GlobalDefaultsBetweenEditorAndEditorConfig;
var
  mJson: TJSONObject;
  mConfigured, mStyle: TFormatStyle;
begin
  mConfigured := TFormatStyle.Default;
  mConfigured.IndentSize := 6;
  mConfigured.KeywordCase := TKeywordCase.Lower;
  mConfigured.Defaults := [TFormatKey.IndentSize, TFormatKey.KeywordCase];
  mJson := Options;
  try
    // Ohne .editorconfig gehen die globalen Vorgaben den Editor-Optionen vor.
    mStyle := TFormatStyles.Resolve(mJson, 'C:\P\Unit1.pas', mConfigured, nil);
    Assert.AreEqual(6, mStyle.IndentSize);
    Assert.AreEqual<TKeywordCase>(TKeywordCase.Lower, mStyle.KeywordCase);
    Assert.IsTrue(mStyle.UseTabs, 'nicht global gesetzt: Editor');
    // .editorconfig des Projekts geht den globalen Vorgaben vor.
    mStyle := TFormatStyles.Resolve(mJson, 'C:\P\Unit1.pas', mConfigured, ReadTabsConfig());
    Assert.AreEqual(3, mStyle.IndentSize);
    Assert.AreEqual<TKeywordCase>(TKeywordCase.Lower, mStyle.KeywordCase, '.editorconfig kennt keine Schreibweise');
  finally
    mJson.Free;
  end;
end;

{ TEditorConfigSectionTests }

procedure TEditorConfigSectionTests.MatchesPathFromConfigFolder(const APattern, APath: string; AExpected: Boolean);
begin
  Assert.AreEqual(AExpected, TEditorConfig.Matches(APattern, APath));
end;

/// <summary>.editorconfig in C:\, C:\P und C:\P\Sub mit je einem Abschnitt mit Pfad.</summary>
function ReadNestedConfigs: TEditorConfigReadFile;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := True;
      if SameText(AFileName, 'C:\.editorconfig') then
      begin
        AText := '[P/**.pas]'#10'max_line_length = 90';
      end
      else if SameText(AFileName, 'C:\P\.editorconfig') then
      begin
        AText := '[Lib/*.pas]'#10'indent_size = 7'#10'[Sub/**.pas]'#10'end_of_line = lf';
      end
      else if SameText(AFileName, 'C:\P\Sub\.editorconfig') then
      begin
        AText := '[Lib/*.pas]'#10'indent_size = 3';
      end
      else
      begin
        Result := False;
      end;
    end;
end;

procedure TEditorConfigSectionTests.EachFileCountsFromItsFolder;
var
  mStyle: TFormatStyle;
begin
  mStyle := TEditorConfig.ForFile('C:\P\Sub\Lib\Unit1.pas', ReadNestedConfigs(), TFormatStyle.Default);
  Assert.AreEqual(3, mStyle.IndentSize);
  Assert.AreEqual(#10, mStyle.EndOfLine);
  Assert.AreEqual(90, mStyle.MaxLineLength);
  mStyle := TEditorConfig.ForFile('C:\P\Unit1.pas', ReadNestedConfigs(), TFormatStyle.Default);
  Assert.AreEqual(TFormatStyle.Default.IndentSize, mStyle.IndentSize);
  Assert.AreEqual('', mStyle.EndOfLine);
end;

procedure TFormatStylesTests.TabWidthCountsOnlyWithoutIndentSize;

  function IndentOf(const ALines: string): Integer;
  begin
    Result := TFormatStyles.Resolve(nil, 'C:\P\Unit1.pas', TFormatStyle.Default,
      function(const AFileName: string; out AText: string): Boolean
      begin
        Result := SameText(AFileName, 'C:\P\.editorconfig');
        AText := 'root = true'#10 + ALines;
      end).IndentSize;
  end;

begin
  Assert.AreEqual(2, IndentOf('[*]'#10'indent_size = tab'#10'tab_width = 8'#10'[*.pas]'#10'indent_size = 2'),
    'spätere Zahl gilt');
  Assert.AreEqual(4, IndentOf('[*.pas]'#10'indent_style = tab'#10'indent_size = 4'#10'tab_width = 8'));
  Assert.AreEqual(8, IndentOf('[*.pas]'#10'indent_style = tab'#10'tab_width = 8'), 'ohne indent_size');
  Assert.AreEqual(8, IndentOf('[*]'#10'indent_size = 2'#10'[*.pas]'#10'indent_size = tab'#10'tab_width = 8'));
end;

initialization
  TDUnitX.RegisterTestFixture(TEditorConfigSectionTests);
  TDUnitX.RegisterTestFixture(TFormatStylesTests);

end.
