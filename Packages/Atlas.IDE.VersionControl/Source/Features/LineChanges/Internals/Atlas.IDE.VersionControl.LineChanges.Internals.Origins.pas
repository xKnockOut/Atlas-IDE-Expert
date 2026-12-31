/// <summary>Ursprung einer Zeile hinter einem Merge für den Hover der Zeilenhistorie: einmal je Zeile im Hintergrund
/// gefragt.</summary>
/// <remarks>
/// Ursprung hinter einem Merge (#2588): Welcher Commit die Zeile wirklich geändert hat und welcher Merge ihn in den
/// Branch brachte, kostet git bzw. svn einen eigenen Lauf (SVN fragt den Server). Darum fragt nur der Hover, je Zeile
/// einmal und immer nur eine Frage zur Zeit; Zeichnen und Vergleich warten nie darauf. Gemerkt wird im Speicher bis
/// Forget (anderer Stand im Repository, andere Datei). Fehler gelten als „ohne Merge“: Der Hover bleibt wie ohne diese
/// Frage. Ohne VCL und Open Tools API. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Internals.Origins;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>AWork im Hintergrund, ADone danach im Hauptthread; False, wenn nichts gestartet wurde
  /// (IAtlasVcsService.Run).</summary>
  TAtlasLineOriginRun = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Zeile, nach deren Ursprung der Hover fragt.</summary>
  TAtlasLineOriginAsk = record
    /// <summary>Arbeitskopie der Datei.</summary>
    Vcs: IAtlasVersionControl;
    /// <summary>Datei auf der Platte.</summary>
    FileName: string;
    /// <summary>Zeile im Stand des Repositorys (Git HEAD, SVN BASE), 0-basiert.</summary>
    Line: Integer;
    /// <summary>Revision, die blame für die Zeile nennt.</summary>
    Revision: string;
  end;

  /// <summary>Gemerkte und laufende Fragen nach dem Ursprung einer Zeile.</summary>
  IAtlasLineOrigins = interface
    ['{5B1F6D0E-93A7-4C28-8E54-7D2A0C6F1B93}']
    /// <summary>Ursprung zu AAsk; False, solange er unbekannt ist oder es keinen Merge gab. Beim ersten Mal läuft die
    /// Frage im Hintergrund an, AChanged folgt im Hauptthread, wenn der Hover danach mehr zeigen kann.</summary>
    function Find(const AAsk: TAtlasLineOriginAsk; const AChanged: TProc; out AOrigin: TAtlasVcsLineOrigin): Boolean;
    /// <summary>Alles vergessen; eine laufende Antwort verfällt.</summary>
    procedure Forget;
  end;

  /// <summary>Merkt die Antworten und fragt nacheinander.</summary>
  TAtlasLineOrigins = class(TInterfacedObject, IAtlasLineOrigins)
  private
    FRun: TAtlasLineOriginRun;
    /// <summary>Antworten je Zeile und Revision; ohne Merge ein leerer Eintrag.</summary>
    FKnown: TDictionary<string, TAtlasVcsLineOrigin>;
    /// <summary>Schlüssel der laufenden Frage; '' = keine.</summary>
    FRunning: string;
    /// <summary>Während der laufenden Frage wollte der Hover eine andere Zeile wissen.</summary>
    FMissed: Boolean;
    /// <summary>Meldung zur laufenden Frage: die des Letzten, der dabei eine mitgab. Wer ohne fragt (Klick), nimmt dem
    /// Hover seine nicht weg.</summary>
    FChanged: TProc;
    /// <summary>Wächst mit Forget; Antworten einer älteren Frage verfallen.</summary>
    FSerial: Integer;
    /// <summary>Fragt AAsk im Hintergrund.</summary>
    procedure Start(const AAsk: TAtlasLineOriginAsk; const AKey: string);
    /// <summary>Antwort AOrigin zu AKey merken und den Hover nachziehen, wenn er mehr zeigen kann.</summary>
    procedure Store(const AKey: string; const AOrigin: TAtlasVcsLineOrigin);
  public
    /// <summary>ARun: Arbeit im Hintergrund.</summary>
    constructor Create(const ARun: TAtlasLineOriginRun);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>AEntry mit Revision, Autor, Zeit und Betreff des Commits hinter dem Merge (#2588); nennt blame ihn
    /// schon selbst (AOrigin.Revision leer), bleibt AEntry, wie er ist.</summary>
    class function EntryOf(const AEntry: TAtlasVcsBlameLine;
      const AOrigin: TAtlasVcsLineOrigin): TAtlasVcsBlameLine; static;
    /// <inheritdoc/>
    function Find(const AAsk: TAtlasLineOriginAsk; const AChanged: TProc; out AOrigin: TAtlasVcsLineOrigin): Boolean;
    /// <inheritdoc/>
    procedure Forget;
  end;

implementation

uses
  Atlas.Text.Lines;

{ TAtlasLineOrigins }

constructor TAtlasLineOrigins.Create(const ARun: TAtlasLineOriginRun);
begin
  inherited Create;
  FRun := ARun;
  FKnown := TDictionary<string, TAtlasVcsLineOrigin>.Create;
end;

destructor TAtlasLineOrigins.Destroy;
begin
  FKnown.Free;
  inherited Destroy;
end;

/// <summary>Ursprung zu AAsk (Hintergrund); leer ohne Merge und bei einem Fehler.</summary>
function LoadOrigin(const AAsk: TAtlasLineOriginAsk): TAtlasVcsLineOrigin;
var
  mSource: IAtlasVcsLineOrigin;
begin
  // Die Versionsverwaltung zählt Zeilen ab 1.
  if not Supports(AAsk.Vcs, IAtlasVcsLineOrigin, mSource) or
    (mSource.LineOrigin(AAsk.FileName, AAsk.Line + 1, AAsk.Revision, Result) <> TAtlasVcsOutcome.Ok) then
  begin
    Result := Default(TAtlasVcsLineOrigin);
  end;
end;

/// <summary>Nennt AOrigin etwas, das blame nicht zeigt?</summary>
function Tells(const AOrigin: TAtlasVcsLineOrigin): Boolean;
begin
  Result := (AOrigin.Revision <> '') or (AOrigin.Merge <> '');
end;

procedure TAtlasLineOrigins.Start(const AAsk: TAtlasLineOriginAsk; const AKey: string);
var
  mKeep: IAtlasLineOrigins;
  mAsk: TAtlasLineOriginAsk;
  mKey: string;
  mSerial: Integer;
  mOrigin: TAtlasVcsLineOrigin;
begin
  // Der Besitzer kann enden, während die Frage läuft: Bis zur Antwort hält mKeep dieses Objekt.
  mKeep := Self;
  mAsk := AAsk;
  mKey := AKey;
  mSerial := FSerial;
  mOrigin := Default(TAtlasVcsLineOrigin);
  FMissed := False;
  FRunning := AKey;
  if not FRun(
    procedure
    begin
      mOrigin := LoadOrigin(mAsk);
    end,
    procedure
    begin
      if (mKeep <> nil) and (mSerial = FSerial) then
      begin
        Store(mKey, mOrigin);
      end;
    end) then
  begin
    FRunning := '';
    FChanged := nil;
  end;
end;

procedure TAtlasLineOrigins.Store(const AKey: string; const AOrigin: TAtlasVcsLineOrigin);
var
  mChanged: TProc;
begin
  // Der Hover fragt in seiner Meldung vielleicht gleich die nächste Zeile.
  mChanged := FChanged;
  FChanged := nil;
  FRunning := '';
  FKnown.AddOrSetValue(AKey, AOrigin);
  if (FMissed or Tells(AOrigin)) and Assigned(mChanged) then
  begin
    mChanged();
  end;
end;

function TAtlasLineOrigins.Find(const AAsk: TAtlasLineOriginAsk; const AChanged: TProc;
  out AOrigin: TAtlasVcsLineOrigin): Boolean;
var
  mKey: string;
begin
  mKey := AAsk.Revision + '|' + IntToStr(AAsk.Line) + '|' + AAsk.FileName;
  if FKnown.TryGetValue(mKey, AOrigin) then
  begin
    Exit(Tells(AOrigin));
  end;
  AOrigin := Default(TAtlasVcsLineOrigin);
  Result := False;
  if FRunning <> '' then
  begin
    FMissed := FMissed or (FRunning <> mKey);
    if Assigned(AChanged) then
    begin
      FChanged := AChanged;
    end;
  end
  else if (AAsk.Line >= 0) and Supports(AAsk.Vcs, IAtlasVcsLineOrigin) then
  begin
    FChanged := AChanged;
    Start(AAsk, mKey);
  end;
end;

class function TAtlasLineOrigins.EntryOf(const AEntry: TAtlasVcsBlameLine;
  const AOrigin: TAtlasVcsLineOrigin): TAtlasVcsBlameLine;
var
  mLine: string;
begin
  Result := AEntry;
  if AOrigin.Revision = '' then
  begin
    Exit;
  end;
  Result.Revision := AOrigin.Revision;
  Result.Author := AOrigin.Author;
  Result.Date := AOrigin.Date;
  Result.RepositoryPath := AOrigin.Path;
  Result.Summary := '';
  // Betreff ist die erste Zeile mit Text.
  for mLine in TTextLines.SplitLines(AOrigin.Message) do
  begin
    if Trim(mLine) <> '' then
    begin
      Result.Summary := Trim(mLine);
      Break;
    end;
  end;
end;

procedure TAtlasLineOrigins.Forget;
begin
  Inc(FSerial);
  FRunning := '';
  FChanged := nil;
  FMissed := False;
  FKnown.Clear;
end;

end.
