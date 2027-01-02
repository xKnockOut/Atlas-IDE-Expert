unit Lsp.Adapters.LoadedLibraries.Tests;

// Tests des Befehls atlas.server.loadedLibraries (#2659): Bibliotheken, die ein Projekt zur Laufzeit lädt
// (external mit Textliteral, LoadLibrary mit Textliteral, bekannte FireDAC-Treiber-Units), ohne Systembibliotheken
// und ohne inaktive Zweige der bedingten Kompilierung; dazu die Pflichtdateien aus atlas.json.

interface

uses
  DUnitX.TestFramework,
  Lsp.Adapters.LoadedLibraries;

type
  [TestFixture]
  TLspLoadedLibrariesTests = class
  private
    /// <summary>Gefundene Bibliotheken von AText für APlatform als "Name:Zeile:Art" durch Komma getrennt.</summary>
    function Found(const AText, APlatform: string): string;
  public
    [Test]
    procedure ExternalWithLiteralIsFound;
    [Test]
    procedure ExternalWithConstantIsNotGuessed;
    [Test]
    procedure ExternalWithoutLibraryIsIgnored;
    [Test]
    procedure LoadLibraryWithLiteralIsFound;
    [Test]
    procedure LoadLibraryWithExpressionIsNotGuessed;
    [Test]
    procedure SystemLibrariesAreSkipped;
    [Test]
    procedure SystemLibrariesDependOnThePlatform;
    [Test]
    procedure InactiveBranchesAreSkipped;
    /// <summary>Prozessorsymbole je Plattform wie beim Compiler (#4586).</summary>
    [Test]
    procedure ProcessorBranchesFollowThePlatform;
    [Test]
    procedure CommentsAndStringsAreIgnored;
    [Test]
    procedure FireDacDriverUnitNamesItsLibrary;
    [Test]
    procedure ExtraDefinesSwitchBranches;
  end;

  [TestFixture]
  TLspLoadedLibrariesCommandTests = class
  private
    FSources: string;
    function Run(const AArguments: string; AWithRequired: Boolean): string;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AnswersLibrariesWithFileAndLine;
    [Test]
    procedure AnswersRequiredFilesOfThePlatform;
    [Test]
    procedure UnreadableFileIsSkipped;
    [Test]
    procedure MissingArgumentsGiveAnError;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json;

const
  cExternalUnit =
    'unit Kasse.Db.Lite;'#10 +
    'interface'#10 +
    'function sqlite3_open(AName: PAnsiChar; var ADb: Pointer): Integer; cdecl;'#10 +
    'implementation'#10 +
    'function sqlite3_open; external ''sqlite3.dll'' name ''sqlite3_open'';'#10 +
    'end.';

{ TLspLoadedLibrariesTests }

function TLspLoadedLibrariesTests.Found(const AText, APlatform: string): string;
var
  mLibrary: TLoadedLibrary;
begin
  Result := '';
  for mLibrary in TLoadedLibraries.Scan(AText, 'Kasse.pas', APlatform, nil) do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + Format('%s:%d:%s', [mLibrary.Name, mLibrary.Line, TLoadedLibraries.KindName(mLibrary.Kind)]);
  end;
end;

procedure TLspLoadedLibrariesTests.ExternalWithLiteralIsFound;
begin
  Assert.AreEqual('sqlite3.dll:5:external', Found(cExternalUnit, 'Win64'));
end;

procedure TLspLoadedLibrariesTests.ExternalWithConstantIsNotGuessed;
begin
  Assert.AreEqual('', Found('implementation'#10'procedure P; external SqliteLib;'#10'end.', 'Win64'));
  // #4619: Auch ein zusammengesetzter Name ist kein Literal.
  Assert.AreEqual('', Found('implementation'#10'procedure P; external ''lib'' + cSuffix;'#10'end.', 'Win64'));
end;

procedure TLspLoadedLibrariesTests.ExternalWithoutLibraryIsIgnored;
begin
  Assert.AreEqual('', Found('implementation'#10'procedure P; external name ''sqlite3_open'';'#10'end.', 'Win64'));
end;

procedure TLspLoadedLibrariesTests.LoadLibraryWithLiteralIsFound;
begin
  Assert.AreEqual('libcrypto-3.dll:3:load,helper.dll:4:load',
    Found('implementation'#10'procedure P;'#10'begin H := LoadLibrary(''libcrypto-3.dll'');'#10 +
    '  G := SafeLoadLibrary(PChar(''helper.dll''), 0);'#10'end;'#10'end.', 'Win64'));
  Assert.AreEqual('ansi.dll:3:load', Found('implementation'#10'procedure P;'#10 +
    'begin H := LoadLibraryExA(''ansi.dll'', 0, 0);'#10'end;'#10'end.', 'Win64'), 'LoadLibraryExA (#4619)');
end;

procedure TLspLoadedLibrariesTests.LoadLibraryWithExpressionIsNotGuessed;
begin
  Assert.AreEqual('', Found('implementation'#10'procedure P;'#10'begin'#10 +
    '  H := LoadLibrary(FName);'#10'  G := LoadLibrary(''lib'' + Suffix);'#10'  F := LoadLibrary(PChar(Dll));'#10 +
    'end;'#10'end.', 'Win64'));
end;

procedure TLspLoadedLibrariesTests.SystemLibrariesAreSkipped;
begin
  Assert.AreEqual('', Found('implementation'#10'function A; external ''kernel32.dll'';'#10 +
    'function B; external ''USER32'';'#10'function C; external ''api-ms-win-core-synch-l1-2-0.dll'';'#10'end.',
    'Win64'));
  Assert.IsTrue(TLoadedLibraries.IsSystemLibrary('Win32', 'Gdi32.dll'));
  Assert.IsFalse(TLoadedLibraries.IsSystemLibrary('Win32', 'sqlite3.dll'));
end;

procedure TLspLoadedLibrariesTests.SystemLibrariesDependOnThePlatform;
begin
  Assert.IsTrue(TLoadedLibraries.IsSystemLibrary('Linux64', 'libc.so.6'));
  Assert.IsTrue(TLoadedLibraries.IsSystemLibrary('Linux64', 'libdl.so.2'));
  Assert.IsTrue(TLoadedLibraries.IsSystemLibrary('OSX64', '/usr/lib/libSystem.dylib'));
  Assert.IsTrue(TLoadedLibraries.IsSystemLibrary('iOSDevice64', '/System/Library/Frameworks/UIKit.framework/UIKit'));
  Assert.IsTrue(TLoadedLibraries.IsSystemLibrary('Android', 'liblog.so'));
  Assert.IsFalse(TLoadedLibraries.IsSystemLibrary('Linux64', 'libsqlite3.so'));
  // libc gibt es unter Windows nicht als System-DLL.
  Assert.IsFalse(TLoadedLibraries.IsSystemLibrary('Win64', 'libc.so.6'));
end;

procedure TLspLoadedLibrariesTests.InactiveBranchesAreSkipped;
const
  cText =
    'implementation'#10 +
    '{$IFDEF LINUX}'#10 +
    'function A; external ''libfoo.so'';'#10 +
    '{$ELSE}'#10 +
    'function A; external ''foo.dll'';'#10 +
    '{$ENDIF}'#10 +
    'end.';
begin
  Assert.AreEqual('foo.dll:5:external', Found(cText, 'Win64'));
  Assert.AreEqual('libfoo.so:3:external', Found(cText, 'Linux64'));
end;

procedure TLspLoadedLibrariesTests.CommentsAndStringsAreIgnored;
begin
  Assert.AreEqual('', Found('implementation'#10'// function A; external ''x.dll'';'#10 +
    '{ H := LoadLibrary(''y.dll''); }'#10'const cText = ''external ''''z.dll'''''';'#10'end.', 'Win64'));
end;

procedure TLspLoadedLibrariesTests.FireDacDriverUnitNamesItsLibrary;
begin
  Assert.AreEqual('libpq.dll:3:driver,libmysql.dll:4:driver',
    Found('unit Kasse;'#10'interface'#10'uses FireDAC.Phys.PG,'#10'  FireDAC.Phys.MySQL, System.SysUtils;'#10 +
    'implementation'#10'end.', 'Win64'));
  // Die Bibliotheken der Treiber unter anderen Plattformen kennt Atlas nicht: nichts raten.
  Assert.AreEqual('', Found('unit Kasse;'#10'interface'#10'uses FireDAC.Phys.PG;'#10'implementation'#10'end.',
    'Android'));
end;

procedure TLspLoadedLibrariesTests.ExtraDefinesSwitchBranches;
const
  cText =
    'implementation'#10 +
    '{$IFDEF OLDDB}'#10 +
    'function A; external ''old.dll'';'#10 +
    '{$ENDIF}'#10 +
    'end.';
var
  mLibraries: TArray<TLoadedLibrary>;
begin
  Assert.AreEqual('', Found(cText, 'Win64'));
  mLibraries := TLoadedLibraries.Scan(cText, 'Kasse.pas', 'Win64', ['OLDDB']);
  Assert.AreEqual(1, Integer(Length(mLibraries)));
  Assert.AreEqual('old.dll', mLibraries[0].Name);
end;

{ TLspLoadedLibrariesCommandTests }

procedure TLspLoadedLibrariesCommandTests.TearDown;
begin
  FSources := '';
end;

function TLspLoadedLibrariesCommandTests.Run(const AArguments: string; AWithRequired: Boolean): string;
var
  mCommand: TLspLoadedLibraries;
  mArguments: TJSONArray;
  mResult: TJSONValue;
begin
  mCommand := TLspLoadedLibraries.Create(
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := AFileName.EndsWith('Kasse.Db.Lite.pas', True);
      if Result then
      begin
        AText := cExternalUnit;
      end;
    end,
    function(const AFileName: string): string
    begin
      Result := '';
      if AWithRequired then
      begin
        Result := '{"Win64":["config\\app.ini","sqlite3.dll"],"*":["license.dat"]}';
      end;
    end);
  try
    mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
    try
      mResult := mCommand.Execute(mArguments);
    finally
      mArguments.Free;
    end;
    try
      Result := mResult.ToJSON([]);
    finally
      mResult.Free;
    end;
  finally
    mCommand.Free;
  end;
end;

procedure TLspLoadedLibrariesCommandTests.AnswersLibrariesWithFileAndLine;
begin
  FSources := Run('[{"platform":"Win64","project":"C:\\P\\Kasse.dproj",' +
    '"files":["C:\\P\\Kasse.Db.Lite.pas","C:\\P\\Kasse.pas"]}]', False);
  Assert.Contains(FSources, '"name":"sqlite3.dll"');
  Assert.Contains(FSources, '"file":"C:\\P\\Kasse.Db.Lite.pas"');
  Assert.Contains(FSources, '"line":5');
  Assert.Contains(FSources, '"kind":"external"');
end;

procedure TLspLoadedLibrariesCommandTests.AnswersRequiredFilesOfThePlatform;
begin
  FSources := Run('[{"platform":"Win64","project":"C:\\P\\Kasse.dproj","files":[]}]', True);
  Assert.Contains(FSources, '"required":["config\\app.ini","sqlite3.dll","license.dat"]');
  FSources := Run('[{"platform":"Linux64","project":"C:\\P\\Kasse.dproj","files":[]}]', True);
  Assert.Contains(FSources, '"required":["license.dat"]');
end;

procedure TLspLoadedLibrariesCommandTests.UnreadableFileIsSkipped;
begin
  FSources := Run('[{"platform":"Win64","project":"C:\\P\\Kasse.dproj","files":["C:\\P\\Fehlt.pas"]}]', False);
  Assert.Contains(FSources, '"libraries":[]');
end;

procedure TLspLoadedLibrariesCommandTests.MissingArgumentsGiveAnError;
begin
  Assert.Contains(Run('[]', False), '"error"');
  Assert.Contains(Run('[{"files":[]}]', False), '"error"');
end;

procedure TLspLoadedLibrariesTests.ProcessorBranchesFollowThePlatform;
const
  cText =
    'implementation'#10 +
    '{$IFDEF CPUX64}'#10 +
    'function A; external ''x64.lib'';'#10 +
    '{$ENDIF}'#10 +
    '{$IFDEF CPUARM64}'#10 +
    'function A; external ''arm64.lib'';'#10 +
    '{$ENDIF}'#10 +
    '{$IFDEF CPUX86}'#10 +
    'function A; external ''x86.lib'';'#10 +
    '{$ENDIF}'#10 +
    'end.';
begin
  Assert.AreEqual('x64.lib:3:external', Found(cText, 'Win64'));
  Assert.AreEqual('x86.lib:9:external', Found(cText, 'Win32'));
  Assert.AreEqual('x64.lib:3:external', Found(cText, 'Linux64'));
  Assert.AreEqual('arm64.lib:6:external', Found(cText, 'Android64'));
  Assert.AreEqual('', Found(cText, 'Android'));
  Assert.AreEqual('arm64.lib:6:external', Found(cText, 'iOSDevice64'));
  Assert.AreEqual('arm64.lib:6:external', Found(cText, 'OSXARM64'));
end;

end.
