/// <summary>Merkt je offener Datei, ob sie auf der Platte lag: Davon hängt ab, ob sie zur Arbeitssitzung eines Branchs
/// gehört.</summary>
/// <remarks>
/// Arbeitssitzung je Branch (#513): Ein Checkout löscht und schreibt Dateien, bevor git den neuen Branch nennt. Wer im
/// Takt nachsähe, welche offenen Dateien es noch gibt, hielte diesen Zwischenstand für den des alten Branchs. Deshalb
/// gehört eine Datei, die einmal auf der Platte lag, bis zum nächsten Wechsel dazu; erst Arrived sieht neu nach. Nie
/// gespeicherte Dateien gehören zu keiner Sitzung.</remarks>
unit Atlas.IDE.VersionControl.Sessions.Hosting.SavedFiles;

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Offene Dateien, die schon auf der Platte lagen.</summary>
  TAtlasBranchSavedFiles = class
  private
    FExists: TFunc<string, Boolean>;
    /// <summary>False: Die Datei lag auf der Platte, der letzte Wechsel hat sie aber entfernt.</summary>
    FFiles: TDictionary<string, Boolean>;
  public
    /// <summary>Noch keine Datei bekannt; AExists sieht auf der Platte nach.</summary>
    constructor Create(const AExists: TFunc<string, Boolean>);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Gehört die offene Datei AFileName zur Sitzung des jetzigen Branchs? Sieht nur nach, solange das nicht
    /// feststeht.</summary>
    function Belongs(const AFileName: string): Boolean;
    /// <summary>Lag die offene Datei AFileName schon einmal auf der Platte?</summary>
    function WasSaved(const AFileName: string): Boolean;
    /// <summary>Der Branch hat gewechselt: sieht zu den offenen Dateien AOpen neu nach und vergisst alle
    /// anderen.</summary>
    procedure Arrived(const AOpen: TArray<string>);
  end;

implementation

uses
  Atlas.Text.PathKeys;

/// <summary>Schlüssel einer Datei ohne Groß-/Kleinschreibung.</summary>
function KeyOf(const AFileName: string): string;
begin
  Result := TPathKeys.KeyOf(AFileName);
end;

{ TAtlasBranchSavedFiles }

constructor TAtlasBranchSavedFiles.Create(const AExists: TFunc<string, Boolean>);
begin
  inherited Create;
  FExists := AExists;
  FFiles := TDictionary<string, Boolean>.Create;
end;

destructor TAtlasBranchSavedFiles.Destroy;
begin
  FFiles.Free;
  inherited Destroy;
end;

function TAtlasBranchSavedFiles.Belongs(const AFileName: string): Boolean;
var
  mThere: Boolean;
begin
  Result := FFiles.TryGetValue(KeyOf(AFileName), mThere) and mThere;
  if not Result and FExists(AFileName) then
  begin
    FFiles.AddOrSetValue(KeyOf(AFileName), True);
    Result := True;
  end;
end;

function TAtlasBranchSavedFiles.WasSaved(const AFileName: string): Boolean;
begin
  Result := FFiles.ContainsKey(KeyOf(AFileName)) or Belongs(AFileName);
end;

procedure TAtlasBranchSavedFiles.Arrived(const AOpen: TArray<string>);
var
  mSaved: TArray<string>;
  mName: string;
begin
  mSaved := nil;
  for mName in AOpen do
  begin
    if WasSaved(mName) then
    begin
      mSaved := mSaved + [mName];
    end;
  end;
  FFiles.Clear;
  for mName in mSaved do
  begin
    FFiles.AddOrSetValue(KeyOf(mName), FExists(mName));
  end;
end;

end.
