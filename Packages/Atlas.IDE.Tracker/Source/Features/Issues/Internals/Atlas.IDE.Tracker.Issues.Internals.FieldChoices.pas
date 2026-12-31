/// <summary>Gemerkte Wertelisten der Felder je Tracker, Projekt und Feld, im Speicher.</summary>
/// <remarks>
/// Wertelisten der Feldleiste (#2434): Eine Auswahl, die schon einmal offen war, geht beim nächsten Mal ohne Abfrage
/// auf. Neue Versionen und Personen des Projekts kommen nach cMaxAgeMinutes an. Nur im Speicher und nur im
/// Hauptthread benutzen.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.FieldChoices;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Fields;

type
  /// <summary>Speicher der Wertelisten.</summary>
  TAtlasIssueFieldChoices = class
  public const
    /// <summary>So lange gilt eine Liste.</summary>
    cMaxAgeMinutes = 10;
  private type
    /// <summary>Eine Werteliste mit dem Zeitpunkt, zu dem sie gemerkt wurde.</summary>
    TEntry = record
      /// <summary>Die Werte in der Reihenfolge des Projekts.</summary>
      Values: TArray<TAtlasIssueFieldValue>;
      /// <summary>Zeitpunkt nach FNow.</summary>
      Stored: TDateTime;
    end;
  private
    /// <summary>Uhr.</summary>
    FNow: TFunc<TDateTime>;
    /// <summary>Listen je Tracker, Projekt und Feld (EntryKey).</summary>
    FEntries: TDictionary<string, TEntry>;
  public
    /// <summary>ANow liefert die Zeit; welche Zeitzone, ist egal.</summary>
    constructor Create(const ANow: TFunc<TDateTime>);
    /// <summary>Gibt die Listen frei.</summary>
    destructor Destroy; override;
    /// <summary>Gemerkte Werte des Felds AFieldId im Projekt AProjectId; False ohne oder nach Ablauf. Eine leere
    /// Liste ist auch eine Antwort.</summary>
    function TryGet(const ATarget: TAtlasTrackerTarget; const AProjectId, AFieldId: string;
      out AValues: TArray<TAtlasIssueFieldValue>): Boolean;
    /// <summary>AValues für das Feld AFieldId im Projekt AProjectId merken.</summary>
    procedure Put(const ATarget: TAtlasTrackerTarget; const AProjectId, AFieldId: string;
      const AValues: TArray<TAtlasIssueFieldValue>);
    /// <summary>Alles vergessen.</summary>
    procedure Clear;
  end;

implementation

const
  /// <summary>Umrechnung der Tage von TDateTime.</summary>
  cMinutesPerDay = 24 * 60;

/// <summary>Schlüssel eines Felds: Server und Projekt des Ziels, dazu die IDs beim Tracker.</summary>
function EntryKey(const ATarget: TAtlasTrackerTarget; const AProjectId, AFieldId: string): string;
begin
  Result := LowerCase(ATarget.Server + '|' + ATarget.Project) + '|' + AProjectId + '|' + AFieldId;
end;

{ TAtlasIssueFieldChoices }

constructor TAtlasIssueFieldChoices.Create(const ANow: TFunc<TDateTime>);
begin
  inherited Create;
  FNow := ANow;
  FEntries := TDictionary<string, TEntry>.Create;
end;

destructor TAtlasIssueFieldChoices.Destroy;
begin
  FEntries.Free;
  inherited;
end;

function TAtlasIssueFieldChoices.TryGet(const ATarget: TAtlasTrackerTarget; const AProjectId, AFieldId: string;
  out AValues: TArray<TAtlasIssueFieldValue>): Boolean;
var
  mEntry: TEntry;
  mKey: string;
begin
  AValues := nil;
  mKey := EntryKey(ATarget, AProjectId, AFieldId);
  Result := FEntries.TryGetValue(mKey, mEntry);
  if Result and ((FNow() - mEntry.Stored) * cMinutesPerDay > cMaxAgeMinutes) then
  begin
    FEntries.Remove(mKey);
    Result := False;
  end;
  if Result then
  begin
    AValues := Copy(mEntry.Values);
  end;
end;

procedure TAtlasIssueFieldChoices.Put(const ATarget: TAtlasTrackerTarget; const AProjectId, AFieldId: string;
  const AValues: TArray<TAtlasIssueFieldValue>);
var
  mEntry: TEntry;
begin
  mEntry.Values := Copy(AValues);
  mEntry.Stored := FNow();
  FEntries.AddOrSetValue(EntryKey(ATarget, AProjectId, AFieldId), mEntry);
end;

procedure TAtlasIssueFieldChoices.Clear;
begin
  FEntries.Clear;
end;

end.
