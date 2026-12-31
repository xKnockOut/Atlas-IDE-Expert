/// <summary>Einträge für das KI-Protokoll aus Sicht der IDE, mit der Methode an der ersten geänderten Zeile.</summary>
/// <remarks>
/// Zu #2049: Zu einer Änderung kommt die Methode an der ersten geänderten Zeile (TAtlasAssistantsLog.MethodAt, von der
/// Shell aus der Gliederung des oberen Editors, wie „Weiterarbeiten“ und get_ide_context); sonst bleibt sie leer.
/// Bearbeitungseingang, zurückgehaltene Änderungen und Zurücknehmen tragen ihre Einträge hierüber ein; Builds und
/// Rückfragen haben keine Methode und schreiben direkt.</remarks>
unit Atlas.IDE.Assistants.Access.Internals.LogEntries;

interface

uses
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.IDE.Assistants.Access.Internals.Log,
  Atlas.IDE.Assistants.Access.Contract.Log;

type
  TAtlasIdeLogEntries = class
  public
    /// <summary>Änderung von ABefore nach AAfter in ALog eintragen (mit Methode); liefert die Kennung, 0 ohne
    /// Protokoll.</summary>
    class function AddEdit(ALog: TAtlasAssistantsLog; AKind: TAtlasAssistantsLogKind; const AFileName: string;
      const AOrigin: TAtlasAssistantOrigin; const ABefore, AAfter: string): Integer; static;
    /// <summary>Eintrag ohne Änderung in ALog (Ablehnung, Build, Frage); ALog darf nil sein.</summary>
    class procedure AddPlain(ALog: TAtlasAssistantsLog; AKind: TAtlasAssistantsLogKind; const AFileName: string;
      const AOrigin: TAtlasAssistantOrigin; const ADetail: string); static;
  end;

implementation

{ TAtlasIdeLogEntries }

class function TAtlasIdeLogEntries.AddEdit(ALog: TAtlasAssistantsLog; AKind: TAtlasAssistantsLogKind;
  const AFileName: string; const AOrigin: TAtlasAssistantOrigin; const ABefore, AAfter: string): Integer;
var
  mEntry: TAtlasAssistantsLogEntry;
begin
  if (ALog = nil) or not ALog.Enabled then
  begin
    Exit(0);
  end;
  mEntry := TAtlasAssistantsLog.EditEntry(AKind, AFileName, AOrigin, ABefore, AAfter);
  if Assigned(ALog.MethodAt) then
  begin
    mEntry.Method := ALog.MethodAt(AFileName, mEntry.Change.FirstLine);
  end;
  Result := ALog.Add(mEntry);
end;

class procedure TAtlasIdeLogEntries.AddPlain(ALog: TAtlasAssistantsLog; AKind: TAtlasAssistantsLogKind;
  const AFileName: string; const AOrigin: TAtlasAssistantOrigin; const ADetail: string);
begin
  if ALog <> nil then
  begin
    ALog.Add(TAtlasAssistantsLog.PlainEntry(AKind, AFileName, AOrigin, ADetail));
  end;
end;

end.
