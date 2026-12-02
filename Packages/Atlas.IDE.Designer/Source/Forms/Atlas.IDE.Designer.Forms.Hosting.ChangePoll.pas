unit Atlas.IDE.Designer.Forms.Hosting.ChangePoll;

// Takt, der teure Arbeit über das ganze Formular (Formulartext schreiben,
// alle Komponenten lesen) nur bei einer Änderung macht, ohne VCL und
// Windows (Ereignis-Karte #612, Atlas-Struktur #609).
// - Änderungen meldet der Designer über IDesignNotification als Zählerstand
//   (TAtlasDesignerOpenWatch.Revision): Komponente eingefügt, gelöscht,
//   geändert, Designer geöffnet oder geschlossen.
// - Due ist wahr, wenn sich der Schlüssel (Datei, Formular) oder der
//   Zählerstand geändert hat, beim ersten Aufruf und spätestens nach
//   AFullMs als Rückfall: Nicht jede Änderung kommt als Meldung (Unit-Text,
//   Änderungen, die der Designer nicht meldet).
// - Reset erzwingt den nächsten Durchlauf (Filter, neues Fenster).

interface

type
  TAtlasDesignerChangePoll = record
  private
    FStarted: Boolean;
    FKey: string;
    FRevision: Cardinal;
    FLastRun: UInt64;
  public
    /// <summary>Durchlauf fällig für Schlüssel AKey, Zählerstand ARevision zur Zeit ANow (ms); merkt sich den Stand,
    /// wenn ja.</summary>
    function Due(const AKey: string; ARevision: Cardinal; ANow, AFullMs: UInt64): Boolean;
    /// <summary>Der nächste Aufruf von Due ist fällig.</summary>
    procedure Reset;
  end;

implementation

function TAtlasDesignerChangePoll.Due(const AKey: string; ARevision: Cardinal; ANow, AFullMs: UInt64): Boolean;
begin
  Result := not FStarted or (AKey <> FKey) or (ARevision <> FRevision) or (ANow < FLastRun) or
    (ANow - FLastRun >= AFullMs);
  if Result then
  begin
    FStarted := True;
    FKey := AKey;
    FRevision := ARevision;
    FLastRun := ANow;
  end;
end;

procedure TAtlasDesignerChangePoll.Reset;
begin
  FStarted := False;
end;

end.
