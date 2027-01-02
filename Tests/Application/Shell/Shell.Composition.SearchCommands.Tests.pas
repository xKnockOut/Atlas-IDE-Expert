unit Shell.Composition.SearchCommands.Tests;

// Befehle der Atlas-Suche im Server: angemeldet und nebenläufig, Quelltext über die Dienste der Komposition.

interface

uses
  DUnitX.TestFramework,
  Shell.Composition.SearchCommands;

type
  [TestFixture]
  TShellSearchCommandsTests = class
  private
    FReads: Integer;
    function NewServices: TShellSearchServices;
    function CountRead(const AFileName: string; out AText: string): Boolean;
  public
    [Setup]
    procedure Setup;
    /// <summary>Die Befehle stehen in executeCommandProvider und laufen nebenläufig.</summary>
    [Test]
    procedure RegistersConcurrentCommands;
    /// <summary>findValue liest eine Datei über den Dienst der Komposition.</summary>
    [Test]
    procedure ValueReadsThroughServices;
    /// <summary>loadedLibraries liest die Quelltexte und die Pflichtdateien über die Dienste der Komposition (#2659).
    /// </summary>
    [Test]
    procedure LibrariesReadThroughServices;
    /// <summary>coChange fragt den Abgleich der Komposition (#3921).</summary>
    [Test]
    procedure CoChangeAsksTheComposition;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Tests.Files,
  Lsp.Adapters.Commands,
  Lsp.Adapters.ValueSearch,
  Lsp.Adapters.MeaningSearch,
  Lsp.Adapters.OutputSearch,
  Lsp.Adapters.ConstantValue,
  Lsp.Adapters.LoadedLibraries,
  Lsp.Adapters.CoChange,
  Lsp.Adapters.RuleOptions,
  Lsp.Adapters.HistorySearch;

{ TShellSearchCommandsTests }

function TShellSearchCommandsTests.NewServices: TShellSearchServices;
begin
  Result := Default(TShellSearchServices);
  Result.ReadText := CountRead;
end;

function TShellSearchCommandsTests.CountRead(const AFileName: string; out AText: string): Boolean;
begin
  Inc(FReads);
  AText := 'unit U;'#10'implementation'#10'const c = 42;'#10'end.';
  Result := True;
end;

procedure TShellSearchCommandsTests.Setup;
begin
  FReads := 0;
end;

procedure TShellSearchCommandsTests.RegistersConcurrentCommands;
var
  mSearch: TShellSearchCommands;
  mCommands: TLspCommands;
  mCapability: TJSONObject;
  mText: string;
begin
  mSearch := nil;
  mCommands := nil;
  try
    mSearch := TShellSearchCommands.Create(NewServices);
    mCommands := TLspCommands.Create;
    mSearch.RegisterCommands(mCommands);
    mCapability := mCommands.Capability;
    try
      mText := mCapability.ToJSON;
    finally
      mCapability.Free;
    end;
    Assert.IsTrue(Pos('"' + TLspValueSearch.cCommand + '"', mText) > 0, mText);
    Assert.IsTrue(mCommands.IsConcurrentCommand(TLspValueSearch.cCommand));
    Assert.IsTrue(mCommands.IsConcurrentCommand(TLspMeaningSearch.cCommand));
    Assert.IsTrue(Pos('"' + TLspOutputSearch.cCommand + '"', mText) > 0, mText);
    Assert.IsTrue(mCommands.IsConcurrentCommand(TLspOutputSearch.cCommand));
    Assert.IsTrue(Pos('"' + TLspConstantValue.cCommand + '"', mText) > 0, mText);
    Assert.IsTrue(mCommands.IsConcurrentCommand(TLspConstantValue.cCommand));
    Assert.IsTrue(Pos('"' + TLspLoadedLibraries.cCommand + '"', mText) > 0, mText);
    Assert.IsTrue(mCommands.IsConcurrentCommand(TLspLoadedLibraries.cCommand));
    Assert.IsTrue(Pos('"' + TLspCoChange.cCommand + '"', mText) > 0, mText);
    Assert.IsTrue(mCommands.IsConcurrentCommand(TLspCoChange.cCommand), 'git darf andere Anfragen nicht aufhalten');
    Assert.IsTrue(Pos('"' + TLspRuleOptions.cCommand + '"', mText) > 0, mText);
    Assert.IsTrue(mCommands.IsConcurrentCommand(TLspRuleOptions.cCommand));
    Assert.IsTrue(Pos('"' + TLspHistorySearch.cCommand + '"', mText) > 0, mText);
    Assert.IsTrue(mCommands.IsConcurrentCommand(TLspHistorySearch.cCommand), 'git sucht im Verlauf');
    Assert.IsTrue(Pos('"' + TLspHistorySearch.cChangeCommand + '"', mText) > 0, mText);
    Assert.IsTrue(mCommands.IsConcurrentCommand(TLspHistorySearch.cChangeCommand), 'git liest einen Commit');
  finally
    mCommands.Free;
    mSearch.Free;
  end;
end;

procedure TShellSearchCommandsTests.ValueReadsThroughServices;
var
  mSearch: TShellSearchCommands;
  mCommands: TLspCommands;
  mArguments: TJSONArray;
  mResult: TJSONValue;
begin
  mSearch := nil;
  mCommands := nil;
  mArguments := nil;
  try
    mSearch := TShellSearchCommands.Create(NewServices);
    mCommands := TLspCommands.Create;
    mArguments := TJSONArray.Create;
    mSearch.RegisterCommands(mCommands);
    mArguments.AddElement(TJSONObject.ParseJSONValue('{"value": "$2A", "uri": "file:///tmp/u.pas"}'));
    mResult := mCommands.Execute(TLspValueSearch.cCommand, mArguments);
    try
      Assert.AreEqual(1, FReads);
      Assert.IsTrue(mResult.ToJSON.Contains('"line":2'), mResult.ToJSON);
    finally
      mResult.Free;
    end;
  finally
    mArguments.Free;
    mCommands.Free;
    mSearch.Free;
  end;
end;

procedure TShellSearchCommandsTests.LibrariesReadThroughServices;
var
  mSearch: TShellSearchCommands;
  mCommands: TLspCommands;
  mArguments: TJSONArray;
  mResult: TJSONValue;
  mServices: TShellSearchServices;
begin
  mSearch := nil;
  mCommands := nil;
  mArguments := nil;
  try
    mServices := NewServices;
    mServices.RequiredFiles :=
      function(const AProjectFile: string): string
      begin
        Result := '{"*": ["license.dat"]}';
      end;
    mSearch := TShellSearchCommands.Create(mServices);
    mCommands := TLspCommands.Create;
    mArguments := TJSONArray.Create;
    mSearch.RegisterCommands(mCommands);
    mArguments.AddElement(TJSONObject.ParseJSONValue('{"platform": "Win64", "project": "/tmp/k.dproj", ' +
      '"files": ["/tmp/u.pas"]}'));
    mResult := mCommands.Execute(TLspLoadedLibraries.cCommand, mArguments);
    try
      Assert.AreEqual(1, FReads);
      Assert.IsTrue(mResult.ToJSON.Contains('"required":["license.dat"]'), mResult.ToJSON);
    finally
      mResult.Free;
    end;
  finally
    mArguments.Free;
    mCommands.Free;
    mSearch.Free;
  end;
end;

procedure TShellSearchCommandsTests.CoChangeAsksTheComposition;
var
  mSearch: TShellSearchCommands;
  mCommands: TLspCommands;
  mArguments: TJSONArray;
  mResult: TJSONValue;
  mServices: TShellSearchServices;
begin
  mSearch := nil;
  mCommands := nil;
  mArguments := nil;
  try
    mServices := NewServices;
    mServices.CoChange :=
      function(const AProjectFile: string; const AUnsaved: TArray<string>): TLspCoChangeAnswer
      begin
        Result := Default(TLspCoChangeAnswer);
        Result.Reason := 'gefragt: ' + ExtractFileName(AProjectFile);
      end;
    mSearch := TShellSearchCommands.Create(mServices);
    mCommands := TLspCommands.Create;
    mArguments := TJSONArray.Create;
    mSearch.RegisterCommands(mCommands);
    mArguments.AddElement(TJSONObject.ParseJSONValue('{"project": ' +
      TJsonText.Quote(TTestData.Native('C:\tmp\k.dproj')) + '}'));
    mResult := mCommands.Execute(TLspCoChange.cCommand, mArguments);
    try
      Assert.AreEqual('{"files":[],"note":"gefragt: k.dproj"}', mResult.ToJSON);
    finally
      mResult.Free;
    end;
  finally
    mArguments.Free;
    mCommands.Free;
    mSearch.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellSearchCommandsTests);

end.
