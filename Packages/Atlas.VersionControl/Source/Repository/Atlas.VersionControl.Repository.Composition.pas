/// <summary>Auswahl der Umsetzung der Versionsverwaltung nach gefundener Arbeitskopie und vcs.provider, samt einmaliger
/// Meldungen.</summary>
/// <remarks>
/// Auswahl der Umsetzung (#571): automatisch nach gefundener Arbeitskopie und
/// nach vcs.provider (auto/git/svn/off).
///   - off: leere Umsetzung (Disabled)
///   - keine Arbeitskopie: leere Umsetzung (NoWorkingCopy)
///   - Arbeitskopie, aber git bzw. svn fehlt: leere Umsetzung (ToolMissing);
///     TAtlasVcsNotices meldet das einmal je Sitzung und Art, Atlas arbeitet
///     ohne diese Versionsverwaltung weiter
///   - sonst Git bzw. SVN über die Kommandozeile
/// Open selbst startet keinen Prozess; es prüft nur Dateien (Arbeitskopie,
/// Programm in PATH) und darf deshalb auch im Hauptthread laufen.</remarks>
unit Atlas.VersionControl.Repository.Composition;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Text.TestSeam;

type
  TAtlasVcsLocate = reference to function(AKind: TAtlasVcsKind): string;

  /// <summary>Einmalige Meldungen der Versionsverwaltung je Sitzung.</summary>
  TAtlasVcsNotices = class
  private class var
    FLock: TCriticalSection;
    FReported: array[TAtlasVcsKind] of Boolean;
    FOnToolMissing: TProc<TAtlasVcsKind>;
  public
    /// <summary>Legt die Sperre für die Meldungen an.</summary>
    class constructor Create;
    /// <summary>Vergisst den Empfänger der Meldungen und gibt die Sperre frei.</summary>
    class destructor Destroy;
    /// <summary>git bzw. svn fehlt: ruft den Empfänger (Listen) beim ersten Mal je Art, aus dem aufrufenden Thread;
    /// True, wenn es diesmal gemeldet wurde.</summary>
    class function ToolMissing(AKind: TAtlasVcsKind): Boolean; static;
    /// <summary>Meldet fehlende Programme erneut (für Tests).</summary>
    [TestSeam]
    class procedure Reset; static;
    /// <summary>AHandler bekommt ab jetzt die Meldung „git bzw. svn fehlt“, einmal je Art; nil = niemand.</summary>
    class procedure Listen(const AHandler: TProc<TAtlasVcsKind>); static;
  end;

  TAtlasVersionControl = class
  public
    /// <summary>Umsetzung für AFolder. ALocate liefert den Pfad von git bzw. svn ('' = fehlt).</summary>
    class function Open(const AFolder: string; AProvider: TAtlasVcsProvider; const ARunner: IAtlasVcsRunner;
      const ALocate: TAtlasVcsLocate; ATimeoutMs: Cardinal): IAtlasVersionControl; overload; static;
    /// <summary>Wie oben; Programme über TAtlasVcsTools.Find, Zeitlimit TAtlasVcsCommand.cDefaultTimeoutMs.</summary>
    class function Open(const AFolder: string; AProvider: TAtlasVcsProvider;
      const ARunner: IAtlasVcsRunner): IAtlasVersionControl; overload; static;
    /// <summary>Umsetzung für eine schon gefundene Arbeitskopie; ohne Programm die leere (ToolMissing).</summary>
    class function ForWorkingCopy(const AWorkingCopy: TAtlasVcsWorkingCopy; const ARunner: IAtlasVcsRunner;
      const AExecutable: string; ATimeoutMs: Cardinal): IAtlasVersionControl; overload; static;
    /// <summary>Wie oben; AFolder ist der gefragte Ordner unter der Wurzel (SVN-Gesamt-Checkout #3410: Ort und
    /// Umschalten im Branch-Ordner, in dem er liegt; '' = Wurzel).</summary>
    class function ForWorkingCopy(const AWorkingCopy: TAtlasVcsWorkingCopy; const AFolder: string;
      const ARunner: IAtlasVcsRunner; const AExecutable: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
      overload; static;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Tools,
  Atlas.VersionControl.Repository.Detection,
  Atlas.VersionControl.Repository.Providers.Git,
  Atlas.VersionControl.Repository.Providers.Svn,
  Atlas.VersionControl.Repository.Null;

{ TAtlasVcsNotices }

class constructor TAtlasVcsNotices.Create;
begin
  FLock := TCriticalSection.Create;
end;

class destructor TAtlasVcsNotices.Destroy;
begin
  FOnToolMissing := nil;
  FreeAndNil(FLock);
end;

class procedure TAtlasVcsNotices.Listen(const AHandler: TProc<TAtlasVcsKind>);
begin
  FLock.Enter;
  try
    FOnToolMissing := AHandler;
  finally
    FLock.Leave;
  end;
end;

class function TAtlasVcsNotices.ToolMissing(AKind: TAtlasVcsKind): Boolean;
var
  mHandler: TProc<TAtlasVcsKind>;
begin
  FLock.Enter;
  try
    Result := not FReported[AKind];
    FReported[AKind] := True;
    mHandler := FOnToolMissing;
  finally
    FLock.Leave;
  end;
  if Result and Assigned(mHandler) then
  begin
    mHandler(AKind);
  end;
end;

class procedure TAtlasVcsNotices.Reset;
var
  mKind: TAtlasVcsKind;
begin
  FLock.Enter;
  try
    for mKind := Low(TAtlasVcsKind) to High(TAtlasVcsKind) do
    begin
      FReported[mKind] := False;
    end;
  finally
    FLock.Leave;
  end;
end;

{ TAtlasVersionControl }

class function TAtlasVersionControl.Open(const AFolder: string; AProvider: TAtlasVcsProvider;
  const ARunner: IAtlasVcsRunner; const ALocate: TAtlasVcsLocate; ATimeoutMs: Cardinal): IAtlasVersionControl;
var
  mWorkingCopy: TAtlasVcsWorkingCopy;
begin
  if AProvider = TAtlasVcsProvider.Off then
  begin
    Exit(TAtlasNullVersionControl.Create(TAtlasVcsOutcome.Disabled));
  end;
  mWorkingCopy := TAtlasVcsDetection.Find(AFolder, AProvider);
  if mWorkingCopy.Kind = TAtlasVcsKind.None then
  begin
    Exit(TAtlasNullVersionControl.Create(TAtlasVcsOutcome.NoWorkingCopy));
  end;
  Result := ForWorkingCopy(mWorkingCopy, ExpandFileName(AFolder), ARunner, ALocate(mWorkingCopy.Kind), ATimeoutMs);
end;

class function TAtlasVersionControl.Open(const AFolder: string; AProvider: TAtlasVcsProvider;
  const ARunner: IAtlasVcsRunner): IAtlasVersionControl;
begin
  Result := Open(AFolder, AProvider, ARunner,
    function(AKind: TAtlasVcsKind): string
    begin
      Result := TAtlasVcsTools.Find(AKind);
    end,
    TAtlasVcsCommand.cDefaultTimeoutMs);
end;

class function TAtlasVersionControl.ForWorkingCopy(const AWorkingCopy: TAtlasVcsWorkingCopy;
  const ARunner: IAtlasVcsRunner; const AExecutable: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
begin
  Result := ForWorkingCopy(AWorkingCopy, '', ARunner, AExecutable, ATimeoutMs);
end;

class function TAtlasVersionControl.ForWorkingCopy(const AWorkingCopy: TAtlasVcsWorkingCopy; const AFolder: string;
  const ARunner: IAtlasVcsRunner; const AExecutable: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
begin
  if AWorkingCopy.Kind = TAtlasVcsKind.None then
  begin
    Exit(TAtlasNullVersionControl.Create(TAtlasVcsOutcome.NoWorkingCopy));
  end;
  if AExecutable = '' then
  begin
    TAtlasVcsNotices.ToolMissing(AWorkingCopy.Kind);
    Exit(TAtlasNullVersionControl.Create(TAtlasVcsOutcome.ToolMissing));
  end;
  if AWorkingCopy.Kind = TAtlasVcsKind.Git then
  begin
    Result := TAtlasGitVersionControl.Create(AWorkingCopy.Root, ARunner, AExecutable, ATimeoutMs);
  end
  else
  begin
    Result := TAtlasSvnVersionControl.Create(AWorkingCopy.Root, ARunner, AExecutable, ATimeoutMs, AFolder);
  end;
end;

end.
