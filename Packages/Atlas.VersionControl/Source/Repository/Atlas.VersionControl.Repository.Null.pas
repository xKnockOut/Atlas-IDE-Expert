/// <summary>Leere Umsetzung der Versionsverwaltung: ohne Arbeitskopie, abgeschaltet oder ohne git bzw. svn; nie ein
/// Prozess.</summary>
/// <remarks>
/// Leere Umsetzung (#571): ohne Arbeitskopie, mit vcs.provider = off oder wenn
/// git bzw. svn fehlt. Alle Aufrufe kehren sofort ohne Prozess zurück und
/// liefern keine Versionsangaben, nie einen Fehler; Outcome sagt, warum. Das
/// gilt auch für IAtlasVcsLocalWork (#762), IAtlasVcsIncoming (#755) und
/// IAtlasVcsUpdate (#764), IAtlasVcsBranching (#765), IAtlasVcsLineHistory (#1275),
/// IAtlasVcsHistory (#1269) und IAtlasVcsComparison (#898).
/// Ein Null-Objekt ist ein Newable und liegt deshalb im Root des Features: Auch Atlas.IDE.Base.Core.VersionControl
/// legt es ohne Modul an, Providers erzeugt weiter nur die Composition.</remarks>
unit Atlas.VersionControl.Repository.Null;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison;

type
  TAtlasNullVersionControl = class(TInterfacedObject, IAtlasVersionControl, IAtlasVcsLocalWork, IAtlasVcsIncoming,
    IAtlasVcsUpdate, IAtlasVcsBranching, IAtlasVcsLineHistory, IAtlasVcsHistory, IAtlasVcsComparison)
  private
    FOutcome: TAtlasVcsOutcome;
  public
    /// <summary>AOutcome: NoWorkingCopy, Disabled oder ToolMissing.</summary>
    constructor Create(AOutcome: TAtlasVcsOutcome); overload;
    /// <summary>Ohne Arbeitskopie (Outcome NoWorkingCopy).</summary>
    constructor Create; overload;
    /// <inheritdoc/>
    function Kind: TAtlasVcsKind;
    /// <inheritdoc/>
    function WorkingCopy: TAtlasVcsWorkingCopy;
    /// <inheritdoc/>
    function Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Blame(const AFileName: string; out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ChangeMarker: string;
    { IAtlasVcsLocalWork }
    /// <inheritdoc/>
    function Branches(out ABranches: TArray<TAtlasVcsBranch>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Stashes(out AStashes: TArray<TAtlasVcsStash>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Remotes(out ANames: TArray<string>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Outgoing(const ABranch, AUpstream: string; AMax: Integer;
      out ACommits: TArray<TAtlasVcsCommit>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ChangesIn(const ARevision: string; out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Push(const ABranch, ARemote, ARemoteRef: string; ASetUpstream: Boolean): TAtlasVcsOutcome;
    { IAtlasVcsIncoming }
    /// <inheritdoc/>
    function Resolve(const ARef: string; out ARevision: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Incoming(const AUpstream: string; const AExclude: TArray<string>; AMax: Integer;
      out ACommits: TArray<TAtlasVcsIncomingCommit>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Fetch(const ARemote: string): TAtlasVcsOutcome;
    { IAtlasVcsUpdate }
    /// <inheritdoc/>
    function Pull: TAtlasVcsOutcome;
    { IAtlasVcsBranching }
    /// <inheritdoc/>
    function BranchExists(const AName: string; out AExists: Boolean): TAtlasVcsOutcome; overload;
    /// <summary>SVN-Optionen (#1290) gelten hier nicht: wie oben.</summary>
    function BranchExists(const AName: string; const AOptions: TAtlasVcsSvnBranchOptions;
      out AExists: Boolean): TAtlasVcsOutcome; overload;
    /// <inheritdoc/>
    function RemoteBranchExists(const AName: string; out AExists: Boolean): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ServerRevision(const APath: string; out ARevision: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function HasExternals(out AHas: Boolean): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function RepositoryPath(out APath: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function RunStep(const AStep: TAtlasVcsBranchStep): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function SwitchBranch(const AName: string): TAtlasVcsOutcome; overload;
    /// <inheritdoc/>
    function SwitchBranch(const AName: string; const AOptions: TAtlasVcsSvnBranchOptions): TAtlasVcsOutcome;
      overload;
    /// <inheritdoc/>
    function HookFolders(out AHooks, AGitDir: string): TAtlasVcsOutcome;
    { IAtlasVcsLineHistory }
    /// <inheritdoc/>
    function Messages(const AFileName: string; const ARevisions: TArray<string>;
      out AMessages: TArray<TAtlasVcsRevisionMessage>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function LineHistory(const AFileName: string; AFirstLine, ALastLine, AMaxRevisions: Integer;
      out ACommits: TArray<TAtlasVcsLineCommit>): TAtlasVcsOutcome;
    { IAtlasVcsHistory }
    /// <inheritdoc/>
    function SearchLog(const AText: string; AMax: Integer; out AEntries: TArray<TAtlasVcsLogEntry>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function AllBranches(const AOptions: TAtlasVcsSvnBranchOptions;
      out ABranches: TArray<TAtlasVcsRef>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Distance(const ABranch, ABase: string; const AOptions: TAtlasVcsSvnBranchOptions;
      out AAhead, ABehind: Integer): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ContentOf(const ARevision: string; const AFile: TAtlasVcsLogFile; ABefore: Boolean;
      out AContent: TBytes): TAtlasVcsOutcome;
    { IAtlasVcsComparison }
    /// <inheritdoc/>
    function ResolveBase(const ABase: TAtlasVcsBase; const AMainBranch: string;
      out AStand: TAtlasVcsBaseStand): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ContentAt(const AFileName: string; const AStand: TAtlasVcsBaseStand; out AContent: TBytes;
      out AFound: Boolean): TAtlasVcsOutcome;
    /// <summary>Grund der leeren Umsetzung, den jeder Aufruf liefert.</summary>
    property Outcome: TAtlasVcsOutcome read FOutcome;
  end;

implementation

{ TAtlasNullVersionControl }

constructor TAtlasNullVersionControl.Create(AOutcome: TAtlasVcsOutcome);
begin
  inherited Create;
  FOutcome := AOutcome;
end;

constructor TAtlasNullVersionControl.Create;
begin
  Create(TAtlasVcsOutcome.NoWorkingCopy);
end;

function TAtlasNullVersionControl.Kind: TAtlasVcsKind;
begin
  Result := TAtlasVcsKind.None;
end;

function TAtlasNullVersionControl.WorkingCopy: TAtlasVcsWorkingCopy;
begin
  Result := TAtlasVcsWorkingCopy.Empty;
end;

function TAtlasNullVersionControl.Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
begin
  AHead := TAtlasVcsHead.Empty;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
begin
  AChanges := nil;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
begin
  AContent := nil;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.Blame(const AFileName: string;
  out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
begin
  ALines := nil;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.ChangeMarker: string;
begin
  Result := '';
end;

function TAtlasNullVersionControl.Branches(out ABranches: TArray<TAtlasVcsBranch>): TAtlasVcsOutcome;
begin
  ABranches := nil;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.Stashes(out AStashes: TArray<TAtlasVcsStash>): TAtlasVcsOutcome;
begin
  AStashes := nil;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.Remotes(out ANames: TArray<string>): TAtlasVcsOutcome;
begin
  ANames := nil;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.Outgoing(const ABranch, AUpstream: string; AMax: Integer;
  out ACommits: TArray<TAtlasVcsCommit>): TAtlasVcsOutcome;
begin
  ACommits := nil;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.ChangesIn(const ARevision: string;
  out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
begin
  AChanges := nil;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.Push(const ABranch, ARemote, ARemoteRef: string;
  ASetUpstream: Boolean): TAtlasVcsOutcome;
begin
  Result := FOutcome;
end;

{ IAtlasVcsIncoming (#755) }

function TAtlasNullVersionControl.Resolve(const ARef: string; out ARevision: string): TAtlasVcsOutcome;
begin
  ARevision := '';
  Result := FOutcome;
end;

function TAtlasNullVersionControl.Incoming(const AUpstream: string; const AExclude: TArray<string>; AMax: Integer;
  out ACommits: TArray<TAtlasVcsIncomingCommit>): TAtlasVcsOutcome;
begin
  ACommits := nil;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.Fetch(const ARemote: string): TAtlasVcsOutcome;
begin
  Result := FOutcome;
end;

{ IAtlasVcsUpdate (#764) }

function TAtlasNullVersionControl.Pull: TAtlasVcsOutcome;
begin
  Result := FOutcome;
end;

{ IAtlasVcsBranching (#765) }

function TAtlasNullVersionControl.BranchExists(const AName: string; out AExists: Boolean): TAtlasVcsOutcome;
begin
  AExists := False;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.BranchExists(const AName: string; const AOptions: TAtlasVcsSvnBranchOptions;
  out AExists: Boolean): TAtlasVcsOutcome;
begin
  Result := BranchExists(AName, AExists);
end;

function TAtlasNullVersionControl.RemoteBranchExists(const AName: string; out AExists: Boolean): TAtlasVcsOutcome;
begin
  AExists := False;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.ServerRevision(const APath: string; out ARevision: string): TAtlasVcsOutcome;
begin
  ARevision := '';
  Result := FOutcome;
end;

function TAtlasNullVersionControl.HasExternals(out AHas: Boolean): TAtlasVcsOutcome;
begin
  AHas := False;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.RepositoryPath(out APath: string): TAtlasVcsOutcome;
begin
  APath := '';
  Result := FOutcome;
end;

function TAtlasNullVersionControl.RunStep(const AStep: TAtlasVcsBranchStep): TAtlasVcsOutcome;
begin
  Result := FOutcome;
end;

function TAtlasNullVersionControl.SwitchBranch(const AName: string): TAtlasVcsOutcome;
begin
  Result := FOutcome;
end;

function TAtlasNullVersionControl.SwitchBranch(const AName: string;
  const AOptions: TAtlasVcsSvnBranchOptions): TAtlasVcsOutcome;
begin
  Result := SwitchBranch(AName);
end;

function TAtlasNullVersionControl.HookFolders(out AHooks, AGitDir: string): TAtlasVcsOutcome;
begin
  AHooks := '';
  AGitDir := '';
  Result := FOutcome;
end;

function TAtlasNullVersionControl.Messages(const AFileName: string; const ARevisions: TArray<string>;
  out AMessages: TArray<TAtlasVcsRevisionMessage>): TAtlasVcsOutcome;
begin
  AMessages := nil;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.LineHistory(const AFileName: string; AFirstLine, ALastLine,
  AMaxRevisions: Integer; out ACommits: TArray<TAtlasVcsLineCommit>): TAtlasVcsOutcome;
begin
  ACommits := nil;
  Result := FOutcome;
end;

{ IAtlasVcsHistory (#1269) }

function TAtlasNullVersionControl.SearchLog(const AText: string; AMax: Integer;
  out AEntries: TArray<TAtlasVcsLogEntry>): TAtlasVcsOutcome;
begin
  AEntries := nil;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.AllBranches(const AOptions: TAtlasVcsSvnBranchOptions;
  out ABranches: TArray<TAtlasVcsRef>): TAtlasVcsOutcome;
begin
  ABranches := nil;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.Distance(const ABranch, ABase: string; const AOptions: TAtlasVcsSvnBranchOptions;
  out AAhead, ABehind: Integer): TAtlasVcsOutcome;
begin
  AAhead := -1;
  ABehind := -1;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.ContentOf(const ARevision: string; const AFile: TAtlasVcsLogFile;
  ABefore: Boolean; out AContent: TBytes): TAtlasVcsOutcome;
begin
  AContent := nil;
  Result := FOutcome;
end;

function TAtlasNullVersionControl.ResolveBase(const ABase: TAtlasVcsBase; const AMainBranch: string;
  out AStand: TAtlasVcsBaseStand): TAtlasVcsOutcome;
begin
  AStand := TAtlasVcsBaseStand.Make('', '');
  Result := FOutcome;
end;

function TAtlasNullVersionControl.ContentAt(const AFileName: string; const AStand: TAtlasVcsBaseStand;
  out AContent: TBytes; out AFound: Boolean): TAtlasVcsOutcome;
begin
  AContent := nil;
  AFound := False;
  Result := FOutcome;
end;

end.
