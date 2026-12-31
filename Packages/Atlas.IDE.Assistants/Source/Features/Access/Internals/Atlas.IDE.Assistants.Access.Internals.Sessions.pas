/// <summary>Assistenten dieser IDE-Sitzung mit Nummer in der Reihenfolge ihres Auftretens, ohne Windows und
/// VCL.</summary>
/// <remarks>
/// Assistenten dieser IDE-Sitzung (#2616), ohne Windows und VCL: Jeder Assistent (Client und Sitzung des MCP-Prozesses,
/// TAtlasAssistantOrigin) bekommt beim ersten Auftrag eine Nummer in der Reihenfolge seines Auftretens. Aus der Nummer
/// wählen KI-Protokoll und Randmarken die Farbe (TAtlasAssistantColors) (Nummer modulo Zahl der Farben); so haben die
/// ersten Assistenten verschiedene Farben, und ein Assistent behält seine, solange das Modul läuft. Unbekannte Herkunft
/// (älterer Server) hat keine Nummer (-1) und wird grau gezeichnet.</remarks>
unit Atlas.IDE.Assistants.Access.Internals.Sessions;

interface

uses
  System.Generics.Collections,
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.Text.TestSeam;

type
  TAtlasAssistantSessions = class
  private
    FOrigins: TList<TAtlasAssistantOrigin>;
    /// <summary>Index des Assistenten AOrigin; -1, wenn er noch keinen Auftrag hatte.</summary>
    function Find(const AOrigin: TAtlasAssistantOrigin): Integer;
  public
    /// <summary>Leere Liste der Assistenten.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Nummer von AOrigin ab 0; ein neuer Assistent bekommt die nächste. -1 für unbekannte Herkunft.
    /// </summary>
    function IndexOf(const AOrigin: TAtlasAssistantOrigin): Integer;
    /// <summary>Wie IndexOf, ohne neue Assistenten aufzunehmen: -1, wenn AOrigin noch keinen Auftrag hatte (für
    /// Tests).</summary>
    [TestSeam]
    function Known(const AOrigin: TAtlasAssistantOrigin): Integer;
    /// <summary>Anzahl der bekannten Assistenten (für Tests).</summary>
    [TestSeam]
    function Count: Integer;
    /// <summary>Alle Assistenten in der Reihenfolge ihres Auftretens (für Tests).</summary>
    [TestSeam]
    function Origins: TArray<TAtlasAssistantOrigin>;
  end;

implementation

{ TAtlasAssistantSessions }

constructor TAtlasAssistantSessions.Create;
begin
  inherited Create;
  FOrigins := TList<TAtlasAssistantOrigin>.Create;
end;

destructor TAtlasAssistantSessions.Destroy;
begin
  FOrigins.Free;
  inherited Destroy;
end;

function TAtlasAssistantSessions.Find(const AOrigin: TAtlasAssistantOrigin): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to FOrigins.Count - 1 do
  begin
    if FOrigins[mIndex].SameAs(AOrigin) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasAssistantSessions.IndexOf(const AOrigin: TAtlasAssistantOrigin): Integer;
var
  mStored: TAtlasAssistantOrigin;
begin
  if not AOrigin.IsKnown then
  begin
    Exit(-1);
  end;
  Result := Find(AOrigin);
  if Result >= 0 then
  begin
    // Name erst später bekannt (Sitzung zuerst): nachtragen.
    mStored := FOrigins[Result];
    if (mStored.Client = '') and (AOrigin.Client <> '') then
    begin
      mStored.Client := AOrigin.Client;
      FOrigins[Result] := mStored;
    end;
    Exit;
  end;
  Result := FOrigins.Add(AOrigin);
end;

function TAtlasAssistantSessions.Known(const AOrigin: TAtlasAssistantOrigin): Integer;
begin
  Result := -1;
  if AOrigin.IsKnown then
  begin
    Result := Find(AOrigin);
  end;
end;

function TAtlasAssistantSessions.Count: Integer;
begin
  Result := FOrigins.Count;
end;

function TAtlasAssistantSessions.Origins: TArray<TAtlasAssistantOrigin>;
begin
  Result := FOrigins.ToArray;
end;

end.
