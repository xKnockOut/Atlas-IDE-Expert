/// <summary>Fragt für Auslöser des Bau-Zwillings im Hintergrund nach Branch und Revision der Arbeitskopie.</summary>
/// <remarks>
/// Auslöser des Bau-Zwillings (#2303): Die Marke der Arbeitskopie ist billig, sagt aber nur, dass sich etwas geändert
/// haben kann. Describe liest sie in jedem Takt; hat sie sich geändert, fragt Ask die Versionsverwaltung im
/// Hintergrund, und spätere Takte bekommen Branch und Revision dazu. Entscheiden tut Atlas.IDE.Build.Twin.Hosting.Auto.
/// - Bei SVN zählen die Revisionen aller Dateien (svnversion): Ein Commit hebt die der Wurzel nicht an.
/// - Ändert sich die Marke während der Frage, gilt die Antwort nicht; der nächste Takt fragt neu.
/// - Antwortet die Versionsverwaltung cMaxTries Mal nicht, gilt die Marke als beantwortet, aber ohne Revision: Dann
///   entscheidet sie allein, und der Auslöser bleibt nicht liegen.
/// - Es läuft höchstens eine Frage. Eine Antwort nach dem Wechsel des Ordners oder der Freigabe zählt nicht.
/// Nur im Hauptthread; allein die Frage selbst läuft im Hintergrund.</remarks>
unit Atlas.IDE.Build.Twin.Hosting.Revision;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Build.Twin.Hosting.Auto;

type
  /// <summary>AWork im Hintergrund, danach ADone im Hauptthread; False, wenn nichts gestartet wurde.</summary>
  TAtlasTwinBackground = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Marke, Branch und Revision der Arbeitskopie eines Ordners.</summary>
  TAtlasTwinRevisionWatch = class
  public const
    /// <summary>So oft fragt die Beobachtung ohne brauchbare Antwort, bevor die Marke allein zählt.</summary>
    cMaxTries = 3;
  private type
    /// <summary>Eine Frage; lebt, bis ihre Antwort da ist.</summary>
    TQuestion = class(TInterfacedObject)
    private
      /// <summary>Wer die Antwort bekommt; nil, wenn sie niemand mehr braucht.</summary>
      FOwner: TAtlasTwinRevisionWatch;
      /// <summary>Gefragte Arbeitskopie.</summary>
      FVcs: IAtlasVersionControl;
      /// <summary>Marke, zu der die Antwort gehört.</summary>
      FMarker: string;
      /// <summary>Branch und Revision; '' ohne brauchbare Antwort.</summary>
      FRevision: string;
      /// <summary>Fragt die Versionsverwaltung (im Hintergrund).</summary>
      procedure Ask;
    public
      /// <summary>Frage von AOwner an AVcs zur Marke AMarker.</summary>
      constructor Create(AOwner: TAtlasTwinRevisionWatch; const AVcs: IAtlasVersionControl; const AMarker: string);
    end;
  private
    /// <summary>Öffnet die Arbeitskopie eines Ordners.</summary>
    FOpen: TFunc<string, IAtlasVersionControl>;
    /// <summary>Startet die Frage im Hintergrund.</summary>
    FRun: TAtlasTwinBackground;
    /// <summary>Ordner, zu dem FVcs gehört.</summary>
    FFolder: string;
    /// <summary>Arbeitskopie von FFolder; nil ohne Ordner.</summary>
    FVcs: IAtlasVersionControl;
    /// <summary>Zuletzt gelesene Marke.</summary>
    FMarker: string;
    /// <summary>Marke, zu der FRevision gehört; '' = noch keine Antwort.</summary>
    FAnsweredMarker: string;
    /// <summary>Branch und Revision zu FAnsweredMarker.</summary>
    FRevision: string;
    /// <summary>Fragen in Folge ohne brauchbare Antwort.</summary>
    FTries: Integer;
    /// <summary>Laufende Frage; nil ohne.</summary>
    FQuestion: TQuestion;
    /// <summary>Hält FQuestion am Leben.</summary>
    FQuestionRef: IInterface;
    /// <summary>Wechselt zum Ordner AFolder und vergisst, was zum vorigen gehört.</summary>
    procedure Enter(const AFolder: string);
    /// <summary>Verzichtet auf die Antwort der laufenden Frage.</summary>
    procedure DropQuestion;
    /// <summary>Die Antwort der laufenden Frage ist da.</summary>
    procedure Answered;
  public
    /// <summary>AOpen öffnet die Arbeitskopie eines Ordners, ARun startet eine Frage im Hintergrund.</summary>
    constructor Create(const AOpen: TFunc<string, IAtlasVersionControl>; const ARun: TAtlasTwinBackground);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Trägt Ordner AFolder, Marke und die bekannte Antwort in AState ein; startet keinen Prozess.</summary>
    procedure Describe(const AFolder: string; var AState: TAtlasTwinAutoState);
    /// <summary>Fragt im Hintergrund nach Branch und Revision, wenn sie zur zuletzt gelesenen Marke noch fehlen.
    /// </summary>
    procedure Ask;
  end;

implementation

uses
  Atlas.Text.PathKeys;

const
  /// <summary>Anhängsel von svnversion: lokal geändert, umgeschaltet, unvollständig. Sie wechseln ohne neuen Stand.
  /// </summary>
  cSvnFlags: array[0..2] of Char = ('M', 'S', 'P');

/// <summary>Branch und Revision von AVcs; '' wenn die Versionsverwaltung nicht antwortet.</summary>
function RevisionOf(const AVcs: IAtlasVersionControl): string;
var
  mHead: TAtlasVcsHead;
  mSvn: IAtlasVcsSvnWorkingCopy;
  mRevision: string;
begin
  Result := '';
  if AVcs.Head(mHead) <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  mRevision := mHead.Revision;
  if Supports(AVcs, IAtlasVcsSvnWorkingCopy, mSvn) then
  begin
    if mSvn.WorkingRevisions(mRevision) <> TAtlasVcsOutcome.Ok then
    begin
      Exit;
    end;
    mRevision := mRevision.TrimRight(cSvnFlags);
  end;
  // Der Trenner bleibt auch ohne Branch und vor dem ersten Commit stehen: Eine Antwort ist nie leer.
  Result := mHead.Branch + ' ' + mRevision;
end;

{ TAtlasTwinRevisionWatch.TQuestion }

constructor TAtlasTwinRevisionWatch.TQuestion.Create(AOwner: TAtlasTwinRevisionWatch;
  const AVcs: IAtlasVersionControl; const AMarker: string);
begin
  inherited Create;
  FOwner := AOwner;
  FVcs := AVcs;
  FMarker := AMarker;
end;

procedure TAtlasTwinRevisionWatch.TQuestion.Ask;
var
  mRevision: string;
begin
  mRevision := RevisionOf(FVcs);
  // Kam der Stand erst während der Frage, gehörte die Antwort sonst zur alten Marke, und der Commit fiele nicht auf.
  if FVcs.ChangeMarker = FMarker then
  begin
    FRevision := mRevision;
  end;
end;

{ TAtlasTwinRevisionWatch }

constructor TAtlasTwinRevisionWatch.Create(const AOpen: TFunc<string, IAtlasVersionControl>;
  const ARun: TAtlasTwinBackground);
begin
  inherited Create;
  FOpen := AOpen;
  FRun := ARun;
end;

destructor TAtlasTwinRevisionWatch.Destroy;
begin
  DropQuestion;
  inherited Destroy;
end;

procedure TAtlasTwinRevisionWatch.DropQuestion;
begin
  if FQuestion <> nil then
  begin
    FQuestion.FOwner := nil;
  end;
  FQuestion := nil;
  FQuestionRef := nil;
end;

procedure TAtlasTwinRevisionWatch.Enter(const AFolder: string);
begin
  DropQuestion;
  FFolder := AFolder;
  FVcs := nil;
  FAnsweredMarker := '';
  FRevision := '';
  FTries := 0;
  if AFolder <> '' then
  begin
    FVcs := FOpen(AFolder);
  end;
end;

procedure TAtlasTwinRevisionWatch.Describe(const AFolder: string; var AState: TAtlasTwinAutoState);
begin
  if not TPathKeys.Same(AFolder, FFolder) then
  begin
    Enter(AFolder);
  end;
  FMarker := '';
  if FVcs <> nil then
  begin
    FMarker := FVcs.ChangeMarker;
  end;
  AState.Folder := AFolder;
  AState.Marker := FMarker;
  AState.AnsweredMarker := FAnsweredMarker;
  AState.Revision := FRevision;
end;

procedure TAtlasTwinRevisionWatch.Ask;
var
  mQuestion: TQuestion;
  mKeep: IInterface;
begin
  if (FMarker = '') or (FMarker = FAnsweredMarker) or (FQuestion <> nil) then
  begin
    Exit;
  end;
  mQuestion := TQuestion.Create(Self, FVcs, FMarker);
  mKeep := mQuestion;
  FQuestion := mQuestion;
  FQuestionRef := mKeep;
  if not FRun(
    procedure
    begin
      mQuestion.Ask;
    end,
    procedure
    begin
      // mKeep hält die Frage, auch wenn die Beobachtung inzwischen freigegeben ist.
      if (mKeep <> nil) and (mQuestion.FOwner <> nil) then
      begin
        mQuestion.FOwner.Answered;
      end;
    end) then
  begin
    DropQuestion;
  end;
end;

procedure TAtlasTwinRevisionWatch.Answered;
begin
  Inc(FTries);
  if (FQuestion.FRevision <> '') or (FTries >= cMaxTries) then
  begin
    FAnsweredMarker := FQuestion.FMarker;
    FRevision := FQuestion.FRevision;
    FTries := 0;
  end;
  DropQuestion;
end;

end.
