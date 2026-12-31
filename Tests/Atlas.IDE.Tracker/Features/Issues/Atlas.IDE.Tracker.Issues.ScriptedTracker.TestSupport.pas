/// <summary>Tracker für Tests, der Schreiben, Regeln, Felder, Zeit und Boards nach Vorgabe beantwortet und sich jeden
/// Aufruf merkt.</summary>
/// <remarks>Alles andere (Adressen, Seiten, Name) kommt vom echten YouTrack-Anbieter. Aufrufe laufen im Hintergrund:
/// Log erst lesen, wenn das Ergebnis im Hauptthread angekommen ist.</remarks>
unit Atlas.IDE.Tracker.Issues.ScriptedTracker.TestSupport;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

type
  /// <summary>Ein Aufruf des Trackers brach mit einer Ausnahme ab.</summary>
  ETrackerCrash = class(Exception);

  /// <summary>YouTrack mit festen Antworten.</summary>
  TScriptedTracker = class(TAtlasYouTrackTracker, IAtlasTrackerProvider, IAtlasTrackerWriter, IAtlasTrackerStateRules, IAtlasTrackerFields,
    IAtlasTrackerTimeWriter, IAtlasTrackerLinkWriter, IAtlasTrackerBoards)
  strict private
    /// <summary>Aufrufe, je mit „|“ abgeschlossen.</summary>
    FLog: string;
    /// <summary>Merkt AText und bricht mit Crashes ab.</summary>
    procedure Called(const AText: string);
    /// <summary>Fehler aus Outcome; None = gelungen.</summary>
    function Failure(out AError: TAtlasCiFetchError): Boolean;
  public
    /// <summary>Ergebnis jedes Schreibens; ohne Vorgabe gelungen.</summary>
    Outcome: TAtlasTrackerWriteResult;
    /// <summary>Jeder Aufruf wirft ETrackerCrash.</summary>
    Crashes: Boolean;
    /// <summary>Regeln des Zustandsfeldes.</summary>
    Rules: TAtlasTrackerStateRules;
    /// <summary>Zustand nach einem Übergang; '' = bleibt.</summary>
    StateAfter: string;
    /// <summary>Einstellungen der Zeiterfassung.</summary>
    Time: TAtlasTrackerTimeSettings;
    /// <summary>Kennung des nächsten angelegten Issues.</summary>
    NewKey: string;
    /// <summary>Stand eines Issues.</summary>
    Issue: TAtlasTrackerDetails;
    /// <summary>Stand des Boards.</summary>
    Board: TAtlasBoardSnapshot;
    /// <summary>Alles gelingt, Zeiterfassung an, keine Zustandsmaschine, leeres Board.</summary>
    constructor Create;
    /// <summary>Leert die Vorgaben.</summary>
    destructor Destroy; override;
    /// <summary>Aufrufe seit dem letzten Mal, je mit „|“ abgeschlossen.</summary>
    function TakeLog: string;
    /// <inheritdoc/>
    function Details(const ACall: TAtlasTrackerCall; const AKey: string; AComments: Boolean;
      out ADetails: TAtlasTrackerDetails; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function Apply(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      const AChange: TAtlasTrackerWrite; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
    /// <summary>Benutzer anna und ben, Zustände Offen und Fertig.</summary>
    function Values(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
      AKind: TAtlasTrackerValueKind; const AField: string; ATimeoutMs: Integer;
      out AValues: TArray<string>): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function StateRules(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey,
      AField: string; ATimeoutMs: Integer; out ARules: TAtlasTrackerStateRules): TAtlasTrackerWriteResult;
    /// <summary>Feld „Version“ mit den Werten 1.0 und 2.0.</summary>
    function FieldValues(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey,
      AField: string; ATimeoutMs: Integer; out AValues: TArray<string>): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function SetField(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey, AField,
      AValue: string; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function TimeSettings(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      ATimeoutMs: Integer; out ASettings: TAtlasTrackerTimeSettings): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function BookTime(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      const AItem: TAtlasTrackerWorkItem; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
    /// <summary>„Zeiterfassung im Projekt aus“ heißt Status 409.</summary>
    function IsTrackingOff(const AResult: TAtlasTrackerWriteResult): Boolean;
    /// <inheritdoc/>
    function CreateSubtask(const ACall: TAtlasTrackerCall; const AParentKey, ATitle, ADescription: string;
      out AKey: string; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function AddLink(const ACall: TAtlasTrackerCall; const AKey: string; AKind: TAtlasTrackerLinkKind;
      const AOtherKey: string; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function LoadBoard(const ARequest: TAtlasBoardRequest; out ASnapshot: TAtlasBoardSnapshot;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function MoveCard(const AMove: TAtlasBoardMove; const ASnapshot: TAtlasBoardSnapshot): TAtlasTrackerWriteResult;
  end;

implementation

const
  /// <summary>Status für „Zeiterfassung im Projekt aus“.</summary>
  cTrackingOff = 409;

{ TScriptedTracker }

constructor TScriptedTracker.Create;
begin
  inherited Create;
  Outcome := TAtlasTrackerWriteResult.Ok;
  Rules := Default(TAtlasTrackerStateRules);
  Issue := TAtlasTrackerDetails.Empty;
  Time.Enabled := True;
  Time.WorkTypes := TArray<string>.Create('Test');
  Board := TAtlasBoardSnapshot.Empty;
end;

destructor TScriptedTracker.Destroy;
begin
  Board := TAtlasBoardSnapshot.Empty;
  Issue := TAtlasTrackerDetails.Empty;
  Rules := Default(TAtlasTrackerStateRules);
  Time.WorkTypes := nil;
  inherited;
end;

procedure TScriptedTracker.Called(const AText: string);
begin
  FLog := FLog + AText + '|';
  if Crashes then
  begin
    raise ETrackerCrash.Create('Tracker abgebrochen');
  end;
end;

function TScriptedTracker.Failure(out AError: TAtlasCiFetchError): Boolean;
begin
  AError := Outcome.Error;
  Result := not Outcome.Succeeded;
end;

function TScriptedTracker.TakeLog: string;
begin
  Result := FLog;
  FLog := '';
end;

function TScriptedTracker.Details(const ACall: TAtlasTrackerCall; const AKey: string; AComments: Boolean;
  out ADetails: TAtlasTrackerDetails; out AError: TAtlasCiFetchError): Boolean;
begin
  ADetails := Issue;
  Called('Issue ' + AKey);
  Result := not Failure(AError);
end;

function TScriptedTracker.Apply(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey: string; const AChange: TAtlasTrackerWrite; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
begin
  Called(Trim(AKey + ' ' + AChange.State + AChange.Transition.Id + ' ' + AChange.Comment));
  Result := Outcome;
  if Result.Succeeded and (AChange.Transition.Id <> '') and (StateAfter <> '') then
  begin
    Rules.Current := StateAfter;
  end;
end;

function TScriptedTracker.Values(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  AKind: TAtlasTrackerValueKind; const AField: string; ATimeoutMs: Integer;
  out AValues: TArray<string>): TAtlasTrackerWriteResult;
begin
  AValues := TArray<string>.Create('anna', 'ben');
  if AKind = TAtlasTrackerValueKind.States then
  begin
    AValues := TArray<string>.Create('Offen', 'Fertig');
  end;
  Called('Werte ' + AField);
  Result := TAtlasTrackerWriteResult.Ok;
end;

function TScriptedTracker.StateRules(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey, AField: string; ATimeoutMs: Integer; out ARules: TAtlasTrackerStateRules): TAtlasTrackerWriteResult;
begin
  ARules := Rules;
  Result := TAtlasTrackerWriteResult.Ok;
end;

function TScriptedTracker.FieldValues(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey, AField: string; ATimeoutMs: Integer; out AValues: TArray<string>): TAtlasTrackerWriteResult;
begin
  AValues := TArray<string>.Create('1.0', '2.0');
  if AField = '' then
  begin
    AValues := TArray<string>.Create('Version', 'Kunde');
  end;
  Result := TAtlasTrackerWriteResult.Ok;
end;

function TScriptedTracker.SetField(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey, AField, AValue: string; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
begin
  Called(AKey + ' ' + AField + '=' + AValue);
  Result := Outcome;
end;

function TScriptedTracker.TimeSettings(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey: string; ATimeoutMs: Integer; out ASettings: TAtlasTrackerTimeSettings): TAtlasTrackerWriteResult;
begin
  ASettings := Time;
  Called('Zeiterfassung ' + AKey);
  Result := Outcome;
end;

function TScriptedTracker.BookTime(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey: string; const AItem: TAtlasTrackerWorkItem; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
begin
  Called(Trim(Format('%s %d min %s', [AKey, AItem.Minutes, AItem.Text])));
  Result := Outcome;
end;

function TScriptedTracker.IsTrackingOff(const AResult: TAtlasTrackerWriteResult): Boolean;
begin
  Result := AResult.Status = cTrackingOff;
end;

function TScriptedTracker.CreateSubtask(const ACall: TAtlasTrackerCall; const AParentKey, ATitle,
  ADescription: string; out AKey: string; out AError: TAtlasCiFetchError): Boolean;
begin
  AKey := NewKey;
  Called('Unteraufgabe ' + AParentKey + ' ' + ATitle);
  Result := not Failure(AError);
end;

function TScriptedTracker.AddLink(const ACall: TAtlasTrackerCall; const AKey: string; AKind: TAtlasTrackerLinkKind;
  const AOtherKey: string; out AError: TAtlasCiFetchError): Boolean;
begin
  Called('Verknüpfung ' + AKey + ' ' + AOtherKey);
  Result := not Failure(AError);
end;

function TScriptedTracker.LoadBoard(const ARequest: TAtlasBoardRequest; out ASnapshot: TAtlasBoardSnapshot;
  out AError: TAtlasCiFetchError): Boolean;
begin
  ASnapshot := Board;
  // Eigene Kopie: Die Ansicht verschiebt Karten in ihrem Stand.
  ASnapshot.Cards := Copy(Board.Cards);
  Called('Board ' + ARequest.BoardId + '/' + ARequest.SprintId);
  Result := not Failure(AError);
end;

function TScriptedTracker.MoveCard(const AMove: TAtlasBoardMove;
  const ASnapshot: TAtlasBoardSnapshot): TAtlasTrackerWriteResult;
begin
  Called(Trim(AMove.Card.Key + ' nach ' + ASnapshot.Columns[AMove.Column].Name + ' ' + AMove.Comment));
  Result := Outcome;
end;

end.
