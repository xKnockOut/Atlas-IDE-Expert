unit Rules.Providers.InstructionFiles.Tests;

// Tests für die Anweisungsdateien mit den eingebauten Regeln über die Zugriffe des Hosts.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleInstructionFilesProviderTests = class
  public
    /// <summary>Liest und schreibt nur über die hineingereichten Zugriffe; danach ist der Abschnitt aktuell.</summary>
    [Test]
    procedure WritesThroughTheHost;
    /// <summary>Sprachcode „de“ gibt den deutschen Abschnitt, alles andere den englischen.</summary>
    [Test]
    procedure LanguageCodeSelectsSection;
    /// <summary>Argumente und Antwort des Befehls.</summary>
    [Test]
    procedure CommandArgumentsAndAnswer;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Rules.Contract.Instructions,
  Rules.Providers.InstructionFiles;

type
  /// <summary>Eine Datei im Speicher.</summary>
  TMemoryFile = class
  public
    /// <summary>Zuletzt geschriebener Inhalt; leer = keine Datei.</summary>
    class var Bytes: TBytes;
    /// <summary>Liest Bytes; False ohne Datei.</summary>
    class function Read(const AFileName: string; out ABytes: TBytes): Boolean; static;
    /// <summary>Merkt ABytes.</summary>
    class function Write(const AFileName: string; const ABytes: TBytes; out AError: string): Boolean; static;
  end;

class function TMemoryFile.Read(const AFileName: string; out ABytes: TBytes): Boolean;
begin
  ABytes := Bytes;
  Result := Length(Bytes) > 0;
end;

class function TMemoryFile.Write(const AFileName: string; const ABytes: TBytes; out AError: string): Boolean;
begin
  AError := '';
  Bytes := ABytes;
  Result := True;
end;

/// <summary>Anbieter über TMemoryFile.</summary>
function NewFiles: IRuleInstructionFiles;
begin
  Result := TRuleInstructionFilesProvider.Create(TMemoryFile.Read, TMemoryFile.Write);
end;

{ TRuleInstructionFilesProviderTests }

procedure TRuleInstructionFilesProviderTests.WritesThroughTheHost;
var
  mFiles: IRuleInstructionFiles;
  mStates: TArray<TInstructionsFile>;
begin
  mFiles := NewFiles;
  TMemoryFile.Bytes := nil;
  try
    mStates := mFiles.Run('Projekt', TServerSettings.Default, 'de', False);
    Assert.AreEqual(Ord(TInstructionsState.Missing), Ord(mStates[0].State));
    Assert.AreEqual(1, mFiles.StaleCount(mStates));
    Assert.AreEqual(0, Integer(Length(TMemoryFile.Bytes)), 'nur gelesen');
    mStates := mFiles.Run('Projekt', TServerSettings.Default, 'de', True);
    Assert.IsTrue(mStates[0].Written);
    mStates := mFiles.Run('Projekt', TServerSettings.Default, 'de', False);
    Assert.AreEqual(Ord(TInstructionsState.Current), Ord(mStates[0].State));
    Assert.AreEqual(0, mFiles.StaleCount(mStates));
  finally
    TMemoryFile.Bytes := nil;
  end;
end;

procedure TRuleInstructionFilesProviderTests.LanguageCodeSelectsSection;
var
  mFiles: IRuleInstructionFiles;
begin
  TMemoryFile.Bytes := nil;
  mFiles := NewFiles;
  Assert.Contains(mFiles.Run('Projekt', TServerSettings.Default, 'de', False)[0].NewSection, '## Prüfregeln');
  Assert.Contains(mFiles.Run('Projekt', TServerSettings.Default, 'en', False)[0].NewSection, '## Code rules');
  Assert.Contains(mFiles.Run('Projekt', TServerSettings.Default, '', False)[0].NewSection, '## Code rules');
end;

procedure TRuleInstructionFilesProviderTests.CommandArgumentsAndAnswer;
var
  mFiles: IRuleInstructionFiles;
  mArguments: TJSONArray;
  mAnswer: TJSONObject;
begin
  mFiles := NewFiles;
  mArguments := TJSONObject.ParseJSONValue('[{"uri": "file:///c:/U.pas", "write": true}]') as TJSONArray;
  try
    Assert.IsTrue(mFiles.WriteRequested(mArguments));
    Assert.AreEqual('file:///c:/U.pas', mFiles.UriOf(mArguments));
  finally
    mArguments.Free;
  end;
  mAnswer := mFiles.ToJson(nil);
  try
    Assert.AreEqual(0, mAnswer.GetValue<Integer>('stale'));
  finally
    mAnswer.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleInstructionFilesProviderTests);

end.
