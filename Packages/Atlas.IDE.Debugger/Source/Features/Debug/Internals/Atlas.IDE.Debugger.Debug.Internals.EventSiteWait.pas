/// <summary>Sprung zur Ausgabestelle, der auf die Antwort des Servers wartet: wann er springt, meldet oder verfällt.
/// </summary>
/// <remarks>
/// Ausgabestellen im Ereignisprotokoll (#4002), ohne IDE und VCL: Ist der Text beim Doppelklick noch unbekannt, fragt
/// das Hosting den Server und springt auf die Antwort, wenn sie innerhalb von cAtlasEventSiteJumpWithinMs kommt. Lief
/// beim Doppelklick schon eine Anfrage ohne den Text, wartet der Sprung auf die nächste. Die Uhrzeit nennt der
/// Aufrufer. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.EventSiteWait;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Contract.EventSites;

type
  /// <summary>Ein Sprung, der auf die Antwort des Servers wartet.</summary>
  TAtlasEventSiteWait = class(TInterfacedObject, IAtlasEventSiteWait)
  private
    /// <summary>Eintrag, zu dessen Stelle es gehen soll.</summary>
    FEntry: TAtlasEventEntry;
    /// <summary>Beginn des Wartens.</summary>
    FSince: UInt64;
    /// <summary>Wartet der Sprung?</summary>
    FWaiting: Boolean;
  public
    /// <inheritdoc/>
    procedure Start(const AEntry: TAtlasEventEntry; ANow: UInt64);
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    function Answered(const ASites: IAtlasEventSites; AComplete, AReplied: Boolean; ANow: UInt64;
      out AFound: TArray<TAtlasEventSite>): TAtlasEventSiteOutcome;
  end;

implementation

{ TAtlasEventSiteWait }

procedure TAtlasEventSiteWait.Start(const AEntry: TAtlasEventEntry; ANow: UInt64);
begin
  FEntry := AEntry;
  FSince := ANow;
  FWaiting := True;
end;

procedure TAtlasEventSiteWait.Stop;
begin
  FEntry := Default(TAtlasEventEntry);
  FWaiting := False;
end;

function TAtlasEventSiteWait.Answered(const ASites: IAtlasEventSites; AComplete, AReplied: Boolean; ANow: UInt64;
  out AFound: TArray<TAtlasEventSite>): TAtlasEventSiteOutcome;
begin
  AFound := nil;
  Result := TAtlasEventSiteOutcome.Nothing;
  if not FWaiting then
  begin
    Exit;
  end;
  if ASites.TryGet(FEntry, AFound) then
  begin
    if ANow - FSince <= cAtlasEventSiteJumpWithinMs then
    begin
      Result := TAtlasEventSiteOutcome.Choose;
    end;
  end
  else if AComplete then
  begin
    // Der Text war noch nicht in der Anfrage: Die nächste fragt nach ihm.
    Exit;
  end
  else if AReplied then
  begin
    Result := TAtlasEventSiteOutcome.Indexing;
  end
  else
  begin
    Result := TAtlasEventSiteOutcome.NoServer;
  end;
  Stop;
end;

end.
