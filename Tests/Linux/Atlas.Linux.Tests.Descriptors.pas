// lsp-ignore-file: unused-unit -- die Testunits nutzen die Unit nur unter {$IFDEF LINUX}
unit Atlas.Linux.Tests.Descriptors;

// Hilfen für die Linux-Tests (#3990): legt einen der Standard-Deskriptoren 0, 1 oder 2 für die Dauer eines Tests
// auf eine Datei oder Pipe und stellt ihn danach wieder her; nimmt dem Prozess für einen Test alle freien
// Deskriptoren (Fehlerpfade von open, socket und dup). Unter Windows ist die Unit leer.

interface

{$IFDEF LINUX}
uses
  BaseUnix;

type
  /// <summary>Ein umgelegter Deskriptor mit der gesicherten Kopie des alten Ziels.</summary>
  TRedirectedFd = record
  private
    FFd: cint;
    FSaved: cint;
  public
    /// <summary>Legt AFd auf ATarget (ein offener Deskriptor, den der Aufrufer weiter selbst schließt).</summary>
    class function Onto(AFd, ATarget: cint): TRedirectedFd; static;
    /// <summary>Legt AFd auf die Datei AFileName, geöffnet mit AFlags (O_RDONLY oder O_WRONLY or O_CREAT).</summary>
    class function OntoFile(AFd: cint; const AFileName: string; AFlags: cint): TRedirectedFd; static;
    /// <summary>Stellt das alte Ziel von AFd wieder her.</summary>
    procedure Restore;
  end;

  /// <summary>Senkt die Grenze offener Deskriptoren (RLIMIT_NOFILE) auf 0: Jedes neue open, socket, dup oder
  /// inotify_init scheitert dann mit EMFILE, bis Restore die alte Grenze zurücksetzt. Offene Deskriptoren bleiben.
  /// </summary>
  TNoFreeDescriptors = record
  private
    FSaved: TRLimit;
    FTaken: Boolean;
  public
    class function Take: TNoFreeDescriptors; static;
    procedure Restore;
  end;
{$ENDIF}

implementation

{$IFDEF LINUX}
uses
  System.SysUtils;

const
  // Oktal 644.
  cFileMode = $1A4;

{ TRedirectedFd }

class function TRedirectedFd.Onto(AFd, ATarget: cint): TRedirectedFd;
begin
  // Gepufferte Ausgabe von Write gehört noch an das alte Ziel.
  Flush(Output);
  Result.FFd := AFd;
  Result.FSaved := FpDup(AFd);
  FpDup2(ATarget, AFd);
end;

class function TRedirectedFd.OntoFile(AFd: cint; const AFileName: string; AFlags: cint): TRedirectedFd;
var
  mFile: cint;
begin
  mFile := FpOpen(PAnsiChar(UTF8String(AFileName)), AFlags, cFileMode);
  if mFile < 0 then
  begin
    raise EInOutError.Create(AFileName);
  end;
  try
    Result := Onto(AFd, mFile);
  finally
    FpClose(mFile);
  end;
end;

procedure TRedirectedFd.Restore;
begin
  if FSaved < 0 then
  begin
    Exit;
  end;
  FpDup2(FSaved, FFd);
  FpClose(FSaved);
  FSaved := -1;
end;

{ TNoFreeDescriptors }

class function TNoFreeDescriptors.Take: TNoFreeDescriptors;
var
  mNone: TRLimit;
begin
  if FpGetRLimit(RLIMIT_NOFILE, @Result.FSaved) <> 0 then
  begin
    raise EOSError.Create('getrlimit');
  end;
  mNone := Result.FSaved;
  mNone.rlim_cur := 0;
  if FpSetRLimit(RLIMIT_NOFILE, @mNone) <> 0 then
  begin
    raise EOSError.Create('setrlimit');
  end;
  Result.FTaken := True;
end;

procedure TNoFreeDescriptors.Restore;
begin
  if not FTaken then
  begin
    Exit;
  end;
  FpSetRLimit(RLIMIT_NOFILE, @FSaved);
  FTaken := False;
end;
{$ENDIF}

end.
