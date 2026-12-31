/// <summary>Verbindung der Teile des Moduls Tracker zu „Meine Issues“ und zum Zugang des Trackers.</summary>
/// <remarks>
/// Rolle Shell: Die Teile IssueMentions (#2139) und IssueCounts (#2440) und „Meine
/// Issues“ selbst reichen dieselben Haken an ihre Dienste weiter. Den Zugang
/// setzt die Anmeldung des Moduls (Install bis Uninstall), die Sitzung der Teil
/// „Meine Issues“, solange er läuft; ohne beides antworten die Haken leer.
/// Hauptthread; nur Transport läuft auch im Hintergrund.</remarks>
unit Atlas.IDE.Tracker.Shell.IssuesLink;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Session;

type
  /// <summary>Haken über Sitzung und Zugang.</summary>
  TAtlasTrackerShellLink = class
  private
    /// <summary>Zugang zum Tracker; der Transport liest ihn im Hintergrund.</summary>
    class var FAccess: IAtlasTrackerAccess;
    /// <summary>„Meine Issues“; nil, solange der Teil nicht läuft.</summary>
    class var FSession: IAtlasIssuesSession;
  public
    /// <summary>Setzt den Zugang; nil löst ihn.</summary>
    class procedure UseAccess(const AAccess: IAtlasTrackerAccess); static;
    /// <summary>Setzt die laufende Sitzung; nil, bevor sie frei wird.</summary>
    class procedure UseSession(const ASession: IAtlasIssuesSession); static;
    /// <summary>„Meine Issues“; nil, solange der Teil nicht läuft.</summary>
    class function Session: IAtlasIssuesSession; static;
    /// <summary>Tracker des aktiven Projekts; False ohne.</summary>
    class function Target(out ATarget: TAtlasTrackerTarget): Boolean; static;
    /// <summary>Anbieter AName; nil, wenn es ihn nicht gibt.</summary>
    class function Provider(AName: string): IAtlasTrackerProvider; static;
    /// <summary>Im Hintergrund: Token aus dem Anmeldespeicher, ohne Dialog; ohne Token kein Transport (kein Netz).
    /// </summary>
    class function Transport(const AProvider: IAtlasTrackerProvider;
      const ATarget: TAtlasTrackerTarget): IAtlasCiTransport; static;
    /// <summary>Fragt das Token zu ATarget ab; False ohne Zugang oder nach Abbruch.</summary>
    class function EnterToken(const AProvider: IAtlasTrackerProvider;
      const ATarget: TAtlasTrackerTarget): Boolean; static;
    /// <summary>Zeigt das Issue AKey wie aus „Meine Issues“.</summary>
    class procedure ShowIssue(ATarget: TAtlasTrackerTarget; AKey: string); static;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Providers.TrackerAccess;

{ TAtlasTrackerShellLink }

class procedure TAtlasTrackerShellLink.UseAccess(const AAccess: IAtlasTrackerAccess);
begin
  FAccess := AAccess;
end;

class procedure TAtlasTrackerShellLink.UseSession(const ASession: IAtlasIssuesSession);
begin
  FSession := ASession;
end;

class function TAtlasTrackerShellLink.Session: IAtlasIssuesSession;
begin
  Result := FSession;
end;

class function TAtlasTrackerShellLink.Target(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  ATarget := TAtlasTrackerTarget.Create('', '', '', '');
  Result := (FSession <> nil) and FSession.CodeTarget(ATarget);
end;

class function TAtlasTrackerShellLink.Provider(AName: string): IAtlasTrackerProvider;
begin
  Result := nil;
  if FAccess <> nil then
  begin
    Result := FAccess.Provider(AName);
  end;
end;

class function TAtlasTrackerShellLink.Transport(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
begin
  Result := TAtlasTrackerAccess.TransportOver(FAccess, AProvider, ATarget);
end;

class function TAtlasTrackerShellLink.EnterToken(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): Boolean;
var
  mAccess: IAtlasTrackerAccess;
begin
  // Eigene Referenz: Meldet sich das Modul bei offenem Dialog ab, bleibt der Zugang bis zum Ende bestehen.
  mAccess := FAccess;
  Result := (mAccess <> nil) and mAccess.EnterToken(AProvider, ATarget);
end;

class procedure TAtlasTrackerShellLink.ShowIssue(ATarget: TAtlasTrackerTarget; AKey: string);
begin
  if FSession <> nil then
  begin
    FSession.Commands.ShowIssue(ATarget, AKey);
  end;
end;

end.
