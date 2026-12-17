/// <summary>Zeilen in der Meldungsansicht der IDE (Gruppe „Atlas“), ohne Zustand von Base (#2929).
/// TAtlasIdeHost.Message und Messages reichen hierher weiter. Nur im Hauptthread.</summary>
unit Atlas.ToolsApi.Windows.Messages;

interface

uses
  System.SysUtils,
  ToolsAPI;

type
  TAtlasIdeMessages = class
  public const
    cGroup = 'Atlas';
  public
    /// <summary>AText als Zeile in der Gruppe „Atlas“ der Meldungsansicht.</summary>
    class procedure Add(const AText: string); static;
    /// <summary>Gruppe AName der Meldungsansicht; legt sie bei Bedarf an.</summary>
    class function Group(const AMessages: IOTAMessageServices; const AName: string): IOTAMessageGroup; static;
    /// <summary>Add als Methodenreferenz für Abläufe, die Zeilen melden.</summary>
    class function Sink: TProc<string>; static;
    /// <summary>Meldungsansicht mit der Gruppe „Atlas“ zeigen (#3433, Knopf „Meldungen öffnen“).</summary>
    class procedure Show; static;
  end;

implementation

{ TAtlasIdeMessages }

class procedure TAtlasIdeMessages.Add(const AText: string);
var
  mMessages: IOTAMessageServices;
begin
  if Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    mMessages.AddTitleMessage(AText, Group(mMessages, cGroup));
  end;
end;

class function TAtlasIdeMessages.Group(const AMessages: IOTAMessageServices;
  const AName: string): IOTAMessageGroup;
begin
  Result := AMessages.GetGroup(AName);
  if Result = nil then
  begin
    Result := AMessages.AddMessageGroup(AName);
  end;
end;

class procedure TAtlasIdeMessages.Show;
var
  mMessages: IOTAMessageServices;
begin
  if Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    mMessages.ShowMessageView(Group(mMessages, cGroup));
  end;
end;

class function TAtlasIdeMessages.Sink(): TProc<string>;
begin
  Result :=
    procedure(AText: string)
    begin
      Add(AText);
    end;
end;

end.
