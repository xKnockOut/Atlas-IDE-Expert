unit Mcp.Internals.Paths.Tests;

// Tests für die Pfadregeln der MCP-Werkzeuge (#99).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpPathGuardTests = class
  public
    [Test]
    procedure RelativeAndAbsoluteInsideRoot;
    [Test]
    procedure RejectsOutsideAndDotDot;
    [Test]
    procedure AllowsLibraryPaths;
    [Test]
    procedure UsesCanonicalizer;
    [Test]
    procedure ContainsNormalizesBothPaths;
    /// <summary>Allows: Arbeitsordner, Bibliothekspfade und weitere Ordner; alles andere, ".." und relative Pfade
    /// nicht, ohne Ausnahme.</summary>
    [Test]
    procedure AllowsStoredPathsInKnownFolders;
    /// <summary>Allows entscheidet über einen fremden Netzwerkpfad, ohne ihn zu öffnen (der Kanonisierer öffnet).
    /// </summary>
    [Test]
    procedure AllowsNeverTouchesForeignNetworkPaths;
    /// <summary>Resolve lehnt einen fremden Netzwerkpfad ab, ohne ihn zu öffnen; einen in den erlaubten Ordnern löst es
    /// auf.</summary>
    [Test]
    procedure ResolveNeverTouchesForeignNetworkPaths;
    /// <summary>Führt der Arbeitsordner im Netz über eine Verknüpfung, gelten seine Pfade wie geöffnet und wie
    /// aufgelöst.</summary>
    [Test]
    procedure LinkedNetworkRootKeepsItsPaths;
    /// <summary>Der Vorsatz \\?\ für lange Pfade ändert nicht, wo eine Datei liegt.</summary>
    [Test]
    procedure LongPathPrefixIsIgnored;
  end;

implementation

uses
  System.SysUtils,
  Mcp.Contract.Errors,
  Mcp.Internals.Paths;

const
  // Wurzel der Plattform: Der Wächter läuft auch im Linux-Server (FPC).
  cDrive = {$IFDEF MSWINDOWS}'C:'{$ELSE}''{$ENDIF};

/// <summary>Absoluter Pfad aus einem Windows-Pfad ohne Laufwerk ('\Projekte\App') mit Laufwerk und Trenner der
/// Plattform.</summary>
function Rooted(const APath: string): string;
begin
  Result := cDrive + StringReplace(APath, '\', PathDelim, [rfReplaceAll]);
end;

/// <summary>Relativer Pfad mit dem Trenner der Plattform.</summary>
function Rel(const APath: string): string;
begin
  Result := StringReplace(APath, '\', PathDelim, [rfReplaceAll]);
end;

{ TMcpPathGuardTests }

procedure TMcpPathGuardTests.RelativeAndAbsoluteInsideRoot;
var
  mGuard: TMcpPathGuard;
begin
  mGuard := TMcpPathGuard.Create(Rooted('\Projekte\App\'));
  try
    Assert.AreEqual(Rooted('\Projekte\App\Source\Main.pas'), mGuard.Resolve(Rel('Source\Main.pas')));
    Assert.AreEqual(Rooted('\Projekte\App\Main.pas'), mGuard.Resolve(cDrive + '/Projekte/App/Main.pas'));
    Assert.AreEqual(Rooted('\Projekte\App\Main.pas'), mGuard.Resolve(Rel('Source\..\Main.pas')));
  finally
    mGuard.Free;
  end;
end;

procedure TMcpPathGuardTests.RejectsOutsideAndDotDot;
var
  mGuard: TMcpPathGuard;
begin
  mGuard := TMcpPathGuard.Create(Rooted('\Projekte\App'));
  try
    Assert.WillRaise(procedure begin mGuard.Resolve(Rooted('\Windows\win.ini')); end, EMcpToolError);
    Assert.WillRaise(procedure begin mGuard.Resolve(Rel('..\Anderes\Geheim.pas')); end, EMcpToolError);
    // Gleicher Anfang, anderer Ordner.
    Assert.WillRaise(procedure begin mGuard.Resolve(Rooted('\Projekte\AppAlt\Main.pas')); end, EMcpToolError);
    Assert.WillRaise(procedure begin mGuard.Resolve(''); end, EMcpToolError);
  finally
    mGuard.Free;
  end;
end;

procedure TMcpPathGuardTests.AllowsLibraryPaths;
var
  mGuard: TMcpPathGuard;
begin
  mGuard := TMcpPathGuard.Create(Rooted('\Projekte\App'),
    function: TArray<string>
    begin
      Result := [Rooted('\Lib\Komponenten\'), ''];
    end);
  try
    Assert.AreEqual(Rooted('\Lib\Komponenten\Grid.pas'), mGuard.Resolve(Rooted('\Lib\Komponenten\Grid.pas')));
    Assert.WillRaise(procedure begin mGuard.Resolve(Rooted('\Lib\Anderes.pas')); end, EMcpToolError);
  finally
    mGuard.Free;
  end;
end;

procedure TMcpPathGuardTests.UsesCanonicalizer;
var
  mGuard: TMcpPathGuard;
begin
  // Eine Junction C:\Projekte\App\Link zeigt nach C:\Fremd: nach dem Auflösen draußen.
  mGuard := TMcpPathGuard.Create(Rooted('\Projekte\App'), nil,
    function(APath: string): string
    begin
      Result := APath.Replace(Rooted('\Projekte\App\Link'), Rooted('\Fremd'));
    end);
  try
    Assert.WillRaise(procedure begin mGuard.Resolve(Rel('Link\Secret.pas')); end, EMcpToolError);
    Assert.AreEqual(Rooted('\Projekte\App\Main.pas'), mGuard.Resolve('Main.pas'));
  finally
    mGuard.Free;
  end;
end;

procedure TMcpPathGuardTests.ContainsNormalizesBothPaths;
begin
  Assert.IsTrue(TMcpPathGuard.Contains(Rooted('\Projekte\App\'), Rooted('\Projekte\App\Source\Main.pas')));
  Assert.IsTrue(TMcpPathGuard.Contains(Rooted('\Projekte\App'), Rooted('\projekte\app\Main.pas')),
    'ohne Groß-/Kleinschreibung');
  Assert.IsTrue(TMcpPathGuard.Contains(Rooted('\Projekte\App\Source\..'), Rooted('\Projekte\App\Main.pas')));
  Assert.IsFalse(TMcpPathGuard.Contains(Rooted('\Projekte\App'), Rooted('\Projekte\App\..\Fremd\Main.pas')),
    '".." führt hinaus');
  Assert.IsFalse(TMcpPathGuard.Contains(Rooted('\Projekte\App'), Rooted('\Projekte\AppAlt\Main.pas')),
    'gleicher Anfang');
  Assert.IsFalse(TMcpPathGuard.Contains('', Rooted('\Projekte\App\Main.pas')));
  Assert.IsFalse(TMcpPathGuard.Contains(Rooted('\Projekte\App'), ''));
end;

procedure TMcpPathGuardTests.AllowsStoredPathsInKnownFolders;
var
  mGuard: TMcpPathGuard;
  mMore: TArray<string>;
begin
  mMore := TArray<string>.Create(Rooted('\Studio\37.0'), '');
  mGuard := TMcpPathGuard.Create(Rooted('\Projekte\App'),
    function: TArray<string>
    begin
      Result := [Rooted('\Lib\Komponenten\'), ''];
    end);
  try
    Assert.IsTrue(mGuard.Allows(Rooted('\Projekte\App\Source\Main.pas'), mMore), 'Arbeitsordner');
    Assert.IsTrue(mGuard.Allows(Rooted('\Lib\Komponenten\Grid.pas'), mMore), 'Bibliothekspfad');
    Assert.IsTrue(mGuard.Allows(Rooted('\Studio\37.0\source\Vcl.pas'), mMore), 'weiterer Ordner');
    Assert.IsFalse(mGuard.Allows(Rooted('\Studio\37.0\source\Vcl.pas'), nil), 'ohne weiteren Ordner');
    Assert.IsFalse(mGuard.Allows(Rooted('\Projekte\App\..\Geheim.pas'), mMore), '".." führt hinaus');
    Assert.IsFalse(mGuard.Allows('Main.pas', mMore), 'relativ');
    Assert.IsFalse(mGuard.Allows('', mMore), 'leer');
  finally
    mGuard.Free;
  end;
end;

procedure TMcpPathGuardTests.AllowsNeverTouchesForeignNetworkPaths;
var
  mGuard: TMcpPathGuard;
  mOpened: string;
begin
  mOpened := '';
  mGuard := TMcpPathGuard.Create(Rooted('\Projekte\App'), nil,
    function(APath: string): string
    begin
      mOpened := mOpened + '|' + APath;
      Result := APath;
    end);
  try
    Assert.IsFalse(mGuard.Allows('//fremd.example/Freigabe/x.pas', nil));
    Assert.IsFalse(mGuard.Allows('\\fremd.example\Freigabe\x.pas', nil));
    // Dieselbe Freigabe in den Schreibweisen des Objektmanagers: Windows öffnet auch sie.
    Assert.IsFalse(mGuard.Allows('/??/UNC/fremd.example/Freigabe/x.pas', nil));
    Assert.IsFalse(mGuard.Allows('\\?\UNC\fremd.example\Freigabe\x.pas', nil));
    Assert.IsFalse(mGuard.Allows('//./UNC/fremd.example/Freigabe/x.pas', nil));
    Assert.IsFalse(mOpened.Contains('fremd.example'), mOpened);
    Assert.IsTrue(mGuard.Allows('//eigen.example/Lib/x.pas', TArray<string>.Create('\\eigen.example\Lib')),
      'Netzwerkpfad unter einem erlaubten Ordner');
  finally
    mGuard.Free;
  end;
end;

/// <summary>Resolve lehnt jeden Pfad aus APaths ab.</summary>
procedure RejectsAll(AGuard: TMcpPathGuard; const APaths: array of string);
var
  mPath: string;
begin
  for mPath in APaths do
  begin
    try
      AGuard.Resolve(mPath);
    except
      on EMcpToolError do
        Continue;
    end;
    Assert.Fail(mPath);
  end;
end;

procedure TMcpPathGuardTests.ResolveNeverTouchesForeignNetworkPaths;
var
  mGuard: TMcpPathGuard;
  mOpened: string;
begin
  mOpened := '';
  mGuard := TMcpPathGuard.Create(Rooted('\Projekte\App'),
    function: TArray<string>
    begin
      Result := TArray<string>.Create('//eigen.example/Lib');
    end,
    function(APath: string): string
    begin
      mOpened := mOpened + '|' + APath;
      Result := APath;
    end);
  try
    RejectsAll(mGuard, ['//fremd.example/Freigabe/x.pas', '\\fremd.example\Freigabe\x.pas',
      '/??/UNC/fremd.example/Freigabe/x.pas', '\\?\UNC\fremd.example\Freigabe\x.pas',
      '//./UNC/fremd.example/Freigabe/x.pas']);
    Assert.IsFalse(mOpened.Contains('fremd.example'), mOpened);
    Assert.IsTrue(mGuard.Resolve('//eigen.example/Lib/x.pas').Contains('eigen.example'), 'erlaubter Netzwerkpfad');
  finally
    mGuard.Free;
  end;
end;

procedure TMcpPathGuardTests.LinkedNetworkRootKeepsItsPaths;
var
  mGuard: TMcpPathGuard;
begin
  mGuard := TMcpPathGuard.Create('//srv.example/aktuell/App', nil,
    function(APath: string): string
    begin
      Result := APath.Replace('aktuell', 'v7');
    end);
  try
    Assert.IsTrue(mGuard.Resolve('//srv.example/aktuell/App/x.pas').Contains('v7'), 'wie geöffnet');
    Assert.IsTrue(mGuard.Resolve('//srv.example/v7/App/x.pas').Contains('v7'), 'aufgelöst');
    Assert.IsTrue(mGuard.Allows('//srv.example/aktuell/App/x.pas', nil));
    RejectsAll(mGuard, ['//srv.example/anderes/x.pas']);
  finally
    mGuard.Free;
  end;
end;

procedure TMcpPathGuardTests.LongPathPrefixIsIgnored;
var
  mGuard: TMcpPathGuard;
begin
  mGuard := TMcpPathGuard.Create(Rooted('\Projekte\App'),
    function: TArray<string>
    begin
      Result := TArray<string>.Create('//eigen.example/Lib');
    end);
  try
    Assert.IsTrue(mGuard.Resolve('//?/UNC/eigen.example/Lib/x.pas').Contains('eigen.example'));
    Assert.IsTrue(mGuard.Allows('//?/UNC/eigen.example/Lib/x.pas', nil));
{$IFDEF MSWINDOWS}
    Assert.AreEqual('C:\Projekte\App\x.pas', mGuard.Resolve('\\?\C:\Projekte\App\x.pas'));
    Assert.IsTrue(mGuard.Allows('\\?\C:\Projekte\App\x.pas', nil));
{$ENDIF}
  finally
    mGuard.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpPathGuardTests);

end.