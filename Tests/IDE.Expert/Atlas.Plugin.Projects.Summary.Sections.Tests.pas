unit Atlas.Plugin.Projects.Summary.Sections.Tests;

// Abschnitt "build" der Projekt-Zusammenfassung: die Vergleichsstände der letzten erfolgreichen Builds (#2637) als
// Liste "references", ohne Datei und ohne Windows.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSummarySectionsTests = class
  public
    /// <summary>Schreiben und Lesen bringen denselben Stand zurück; leere Felder fehlen im Text.</summary>
    [Test]
    procedure ReferencesRoundTrip;
    /// <summary>Einträge ohne Konfiguration fallen weg; Zahl der Stände und der Schlüssel ist begrenzt.</summary>
    [Test]
    procedure ReferencesReadIsLimitedAndSkipsInvalid;
    /// <summary>Unbekannte Felder eines Eintrags bleiben beim Schreiben erhalten.</summary>
    [Test]
    procedure ReferencesKeepUnknownFields;
    /// <summary>#2639: Schreiben und Lesen der Übersteuerungen bringen denselben Stand zurück.</summary>
    [Test]
    procedure GateRoundTrip;
    /// <summary>#2639: Einträge ohne Grund fallen weg, die Liste ist begrenzt; ohne Abschnitt ist nichts bekannt.
    /// </summary>
    [Test]
    procedure GateReadSkipsInvalidAndIsLimited;
    /// <summary>#2639: Unbekannte Felder des Abschnitts und der Einträge bleiben erhalten.</summary>
    [Test]
    procedure GateKeepsUnknownFields;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.Projects.Summary.Sections;

function ParseObject(const AText: string): TJSONObject;
begin
  Result := TJSONObject.ParseJSONValue(AText) as TJSONObject;
end;

procedure TAtlasSummarySectionsTests.ReferencesRoundTrip;
var
  mReferences, mRead: TArray<TAtlasProjectBuildReference>;
  mReference: TAtlasProjectBuildReference;
  mJson: TJSONArray;
  mSection: TJSONObject;
begin
  mReference := Default(TAtlasProjectBuildReference);
  mReference.Configuration := 'Release';
  mReference.Platform := 'Win32';
  mReference.Kind := 'build';
  mReference.At := EncodeDate(2026, 12, 9) + EncodeTime(8, 30, 0, 0);
  mReference.DurationMs := 41000;
  mReference.OutputName := 'Kasse.exe';
  mReference.OutputBytes := 3145728;
  mReference.Messages := TArray<string>.Create('W1000|debug.viewer.pas|Text', 'H2164|a.pas|Variable');
  mReferences := TArray<TAtlasProjectBuildReference>.Create(mReference);
  mReference := Default(TAtlasProjectBuildReference);
  mReference.Configuration := 'Debug';
  mReference.Platform := 'Win64';
  mReference.Kind := 'make';
  mReferences := mReferences + [mReference];
  mJson := TAtlasSummarySections.ReferencesJson(mReferences, nil);
  mSection := TJSONObject.Create;
  try
    mSection.AddPair('references', mJson);
    Assert.AreEqual('{"references":[{"configuration":"Release","platform":"Win32","kind":"build",' +
      '"at":"2026-12-09T08:30:00Z","durationMs":41000,"output":"Kasse.exe","outputBytes":3145728,' +
      '"messages":["W1000|debug.viewer.pas|Text","H2164|a.pas|Variable"]},' +
      '{"configuration":"Debug","platform":"Win64","kind":"make"}]}', mSection.ToJSON([]));
    mRead := TAtlasSummarySections.ReferencesOf(mSection);
  finally
    mSection.Free;
  end;
  Assert.AreEqual(2, Integer(Length(mRead)));
  Assert.AreEqual('Release', mRead[0].Configuration);
  Assert.AreEqual('build', mRead[0].Kind);
  Assert.AreEqual(41000, mRead[0].DurationMs);
  Assert.AreEqual('Kasse.exe', mRead[0].OutputName);
  Assert.AreEqual(Int64(3145728), mRead[0].OutputBytes);
  Assert.AreEqual(2, Integer(Length(mRead[0].Messages)));
  Assert.AreEqual('H2164|a.pas|Variable', mRead[0].Messages[1]);
  Assert.AreEqual(0, mRead[1].DurationMs);
  Assert.AreEqual(0, Integer(Length(mRead[1].Messages)));
end;

procedure TAtlasSummarySectionsTests.ReferencesReadIsLimitedAndSkipsInvalid;
var
  mSection: TJSONObject;
  mRead: TArray<TAtlasProjectBuildReference>;
  mText: string;
  mIndex: Integer;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasSummarySections.ReferencesOf(nil))), 'ohne Abschnitt');
  mText := '{"references":[{"platform":"Win32","kind":"build"},"kein Objekt",{"configuration":"Debug","platform":' +
    '"Win32","kind":"build","messages":[';
  for mIndex := 1 to TAtlasProjectBuild.cMaxMessages + 5 do
  begin
    if mIndex > 1 then
    begin
      mText := mText + ',';
    end;
    mText := mText + '"W1000|a.pas|' + IntToStr(mIndex) + '"';
  end;
  mText := mText + ']}';
  for mIndex := 1 to TAtlasProjectBuild.cMaxReferences + 2 do
  begin
    mText := mText + ',{"configuration":"R' + IntToStr(mIndex) + '","platform":"Win32","kind":"build"}';
  end;
  mText := mText + ']}';
  mSection := ParseObject(mText);
  try
    mRead := TAtlasSummarySections.ReferencesOf(mSection);
  finally
    mSection.Free;
  end;
  Assert.AreEqual(TAtlasProjectBuild.cMaxReferences, Integer(Length(mRead)), 'höchstens cMaxReferences');
  Assert.AreEqual('Debug', mRead[0].Configuration, 'ohne Konfiguration übersprungen');
  Assert.AreEqual(TAtlasProjectBuild.cMaxMessages, Integer(Length(mRead[0].Messages)), 'Schlüssel begrenzt');
end;

procedure TAtlasSummarySectionsTests.ReferencesKeepUnknownFields;
var
  mSection, mWritten: TJSONObject;
  mRead: TArray<TAtlasProjectBuildReference>;
  mJson: TJSONArray;
begin
  mSection := ParseObject('{"references":[{"configuration":"Release","platform":"Win32","kind":"build",' +
    '"durationMs":10,"signed":true}]}');
  mWritten := TJSONObject.Create;
  try
    mRead := TAtlasSummarySections.ReferencesOf(mSection);
    mRead[0].DurationMs := 20;
    mJson := TAtlasSummarySections.ReferencesJson(mRead, mSection);
    mWritten.AddPair('references', mJson);
    Assert.AreEqual('{"references":[{"configuration":"Release","platform":"Win32","kind":"build",' +
      '"durationMs":20,"signed":true}]}', mWritten.ToJSON([]));
  finally
    mWritten.Free;
    mSection.Free;
  end;
end;

procedure TAtlasSummarySectionsTests.GateRoundTrip;
var
  mGate, mRead: TAtlasProjectGate;
  mEntry: TAtlasProjectGateOverride;
  mJson: TJSONObject;
begin
  mEntry := Default(TAtlasProjectGateOverride);
  mEntry.At := EncodeDate(2026, 12, 9) + EncodeTime(8, 30, 0, 0);
  mEntry.Source := 'gate';
  mEntry.Branch := 'main';
  mEntry.Commit := 'a1b2c3d';
  mEntry.Reason := 'Probe für den Absturz beim Speichern';
  mEntry.Kinds := [TAtlasProjectGateKind.Create('metric-method-length', 2),
    TAtlasProjectGateKind.Create('unused-uses', 1)];
  mGate := TAtlasProjectGate.Empty;
  mGate.Remember(mEntry);
  mJson := TAtlasSummarySections.GateJson(mGate, nil);
  try
    mRead := TAtlasSummarySections.GateOf(mJson);
  finally
    mJson.Free;
  end;
  Assert.IsTrue(mRead.Known);
  Assert.AreEqual(1, Integer(Length(mRead.Overrides)));
  Assert.AreEqual('gate', mRead.Overrides[0].Source);
  Assert.AreEqual('main', mRead.Overrides[0].Branch);
  Assert.AreEqual('a1b2c3d', mRead.Overrides[0].Commit);
  Assert.AreEqual('Probe für den Absturz beim Speichern', mRead.Overrides[0].Reason);
  Assert.AreEqual(2, Integer(Length(mRead.Overrides[0].Kinds)));
  Assert.AreEqual('metric-method-length', mRead.Overrides[0].Kinds[0].Rule);
  Assert.AreEqual(2, mRead.Overrides[0].Kinds[0].Count);
  Assert.IsTrue(Abs(mEntry.At - mRead.Overrides[0].At) < 1 / 86400, 'Zeit auf die Sekunde');
end;

procedure TAtlasSummarySectionsTests.GateReadSkipsInvalidAndIsLimited;
var
  mSection: TJSONObject;
  mRead: TAtlasProjectGate;
  mText: string;
  mIndex: Integer;
begin
  Assert.IsFalse(TAtlasSummarySections.GateOf(nil).Known, 'ohne Abschnitt');
  mText := '{"overrides":[{"at":"2026-12-09T08:30:00Z","branch":"main"},"kein Objekt"';
  for mIndex := 1 to TAtlasProjectGate.cMaxOverrides + 3 do
  begin
    mText := mText + ',{"at":"2026-12-09T08:30:00Z","reason":"Grund ' + IntToStr(mIndex) + '"}';
  end;
  mText := mText + ']}';
  mSection := ParseObject(mText);
  try
    mRead := TAtlasSummarySections.GateOf(mSection);
  finally
    mSection.Free;
  end;
  Assert.IsTrue(mRead.Known);
  Assert.AreEqual(TAtlasProjectGate.cMaxOverrides, Integer(Length(mRead.Overrides)), 'höchstens cMaxOverrides');
  Assert.AreEqual('Grund 1', mRead.Overrides[0].Reason, 'ohne Grund übersprungen, Reihenfolge bleibt');
end;

procedure TAtlasSummarySectionsTests.GateKeepsUnknownFields;
var
  mSection, mWritten: TJSONObject;
  mRead: TAtlasProjectGate;
begin
  mSection := ParseObject('{"overrides":[{"at":"2026-12-09T08:30:00Z","reason":"Probe","signed":true}],"note":1}');
  try
    mRead := TAtlasSummarySections.GateOf(mSection);
    mRead.Overrides[0].Reason := 'Notfall';
    mWritten := TAtlasSummarySections.GateJson(mRead, mSection);
    try
      Assert.AreEqual('{"overrides":[{"at":"2026-12-09T08:30:00Z","reason":"Notfall","signed":true}],"note":1}',
        mWritten.ToJSON([]));
    finally
      mWritten.Free;
    end;
  finally
    mSection.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSummarySectionsTests);

end.
