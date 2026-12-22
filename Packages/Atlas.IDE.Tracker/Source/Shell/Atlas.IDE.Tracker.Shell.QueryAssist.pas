/// <summary>Hilfe beim Tippen von Abfragen für die Eingabefelder des Moduls (#2438).</summary>
/// <remarks>
/// Eine Hilfe für alle Felder: Getippt wird immer nur in einem, und alle
/// teilen sich gemerkte Antworten und die Pause nach einem Fehler. Die
/// Komposition setzt den Zugang bei der Anmeldung des Moduls und nimmt ihn beim
/// Abmelden zurück; danach fragt auch ein noch offenes Feld nicht mehr.
/// Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Shell.QueryAssist;

interface

uses
  Atlas.IDE.Tracker.Issues.Connections,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.IdeQueryAssist;

type
  /// <summary>Liefert den Eingabefeldern die Hilfe und das Ziel der Fragen.</summary>
  TAtlasTrackerShellQueryAssist = class
  private
    /// <summary>Gemeinsame Hilfe; nil ohne Zugang.</summary>
    class var FAssist: TAtlasIdeQueryAssist;
    /// <summary>Hält FAssist.</summary>
    class var FAssistRef: IAtlasQueryAssist;
    /// <summary>Haken der Hilfe über AAccess.</summary>
    class function Hooks(const AAccess: IAtlasTrackerAccess): TAtlasQueryAssistHooks; static;
  public
    /// <summary>Zugang zum Tracker ab der Anmeldung des Moduls; nil beim Abmelden: laufende Fragen abbrechen.
    /// </summary>
    class procedure UseAccess(const AAccess: IAtlasTrackerAccess); static;
    /// <summary>Hilfe für ein Eingabefeld; nil mit issues.queryAssist aus oder ohne Zugang.</summary>
    class function Current: IAtlasQueryAssist; static;
    /// <summary>Tracker, bei dem zu AQuery gefragt wird: der ihrer Verbindung, ohne Angabe der ersten in
    /// AConnections; False ohne passende Verbindung.</summary>
    class function TargetOf(const AConnections: TArray<TAtlasTrackerConnection>; const AQuery: TAtlasTrackerQuery;
      out ATarget: TAtlasTrackerTarget): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.Settings.Access;

{ TAtlasTrackerShellQueryAssist }

class function TAtlasTrackerShellQueryAssist.Hooks(const AAccess: IAtlasTrackerAccess): TAtlasQueryAssistHooks;
var
  mAccess: IAtlasTrackerAccess;
begin
  mAccess := AAccess;
  Result := Default(TAtlasQueryAssistHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mAccess.Provider(AName);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mAccess.Transport(AProvider, ATarget);
    end;
end;

class procedure TAtlasTrackerShellQueryAssist.UseAccess(const AAccess: IAtlasTrackerAccess);
begin
  if FAssist <> nil then
  begin
    FAssist.Stop;
  end;
  FAssist := nil;
  FAssistRef := nil;
  if AAccess <> nil then
  begin
    FAssist := TAtlasIdeQueryAssist.Create(Hooks(AAccess));
    FAssistRef := FAssist;
  end;
end;

class function TAtlasTrackerShellQueryAssist.Current: IAtlasQueryAssist;
begin
  Result := nil;
  if TAtlasSettings.Current.IssuesQueryAssist then
  begin
    Result := FAssistRef;
  end;
end;

class function TAtlasTrackerShellQueryAssist.TargetOf(const AConnections: TArray<TAtlasTrackerConnection>;
  const AQuery: TAtlasTrackerQuery; out ATarget: TAtlasTrackerTarget): Boolean;
var
  mConnection: TAtlasTrackerConnection;
begin
  Result := False;
  for mConnection in AConnections do
  begin
    if (AQuery.Connection = '') or SameText(mConnection.Name, AQuery.Connection) then
    begin
      ATarget := TAtlasTrackerTarget.Create(mConnection.Provider, mConnection.Url, AQuery.Project, AQuery.Query);
      ATarget.Language := mConnection.Language;
      Exit(True);
    end;
  end;
end;

end.
