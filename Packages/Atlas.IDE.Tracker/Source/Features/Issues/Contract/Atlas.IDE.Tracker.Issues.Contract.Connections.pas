/// <summary>Vertrag der Tracker-Verbindungen: Verbindung, Prüfung der Adresse und Zustand des Tokens.</summary>
/// <remarks>
/// Tracker-Verbindungen (#1260), ohne VCL und Open Tools API: Name, Anbieter und Adresse eines Trackers mit den Werten
/// für Beginnen und Beenden (#1266), dazu das Ergebnis der Prüfung einer Adresse und der Zustand des Tokens. Lesen,
/// Schreiben und Prüfen der Liste liegen im Feature.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Connections;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Herkunft einer Verbindung.</summary>
  TAtlasTrackerConnectionSource = (Personal, TeamFile);
  /// <summary>Ergebnis der Prüfung einer Adresse.</summary>
  TAtlasTrackerUrlCheck = (Valid, Empty, NotHttps, WithUser, Invalid);
  /// <summary>Zustand des Tokens einer Verbindung.</summary>
  TAtlasTrackerTokenState = (Missing, Saved, Verified, Rejected, Unreachable, Unexpected);
{$SCOPEDENUMS OFF}

  TAtlasTrackerConnection = record
  public const
    /// <summary>Werte von GitHubLinkBranch, wie in JSON.</summary>
    cOn = 'true';
    cOff = 'false';
  public
    /// <summary>Eindeutiger, frei wählbarer Name, z. B. "Firma".</summary>
    Name: string;
    /// <summary>Anbieter klein: "youtrack", "github".</summary>
    Provider: string;
    /// <summary>Adresse ohne „/“ am Ende, z. B. "https://youtrack.firma.local".</summary>
    Url: string;
    /// <summary>Sprache der Oberfläche ("de", "en"), erkannt beim Prüfen (#1263); '' = unbekannt.</summary>
    Language: string;
    Source: TAtlasTrackerConnectionSource;
    /// <summary>Zustand beim Beginnen und Beenden je Verbindung (#1266); leer = globale Einstellung.</summary>
    StateField: string;
    AssigneeField: string;
    StartState: string;
    EndStates: TArray<string>;
    /// <summary>Felder im Beenden-Dialog (#2123); leer = globale Einstellung.</summary>
    EndFields: TArray<string>;
    /// <summary>Prüfzustände je Verbindung (#2126, #2127); leer = issues.reviewStates.</summary>
    ReviewStates: TArray<string>;
    /// <summary>GitHub: "project" oder "label" (#2134); '' = issues.github.stateTarget.</summary>
    GitHubStateTarget: string;
    /// <summary>GitHub: Projekt „owner/nummer“ (#2134); '' = issues.github.project.</summary>
    GitHubProject: string;
    /// <summary>GitHub: Branch beim Beginnen anlegen und verknüpfen (#2138): cOn, cOff; '' =
    /// issues.github.linkBranch.</summary>
    GitHubLinkBranch: string;
    /// <summary>GitHub: Ziel-Branch des Pull Requests beim Beenden (#2136); '' = issues.github.prBase.</summary>
    GitHubPrBase: string;
    /// <summary>Verbindung ohne Leerraum am Rand; Anbieter klein.</summary>
    class function Create(const AName, AProvider, AUrl: string): TAtlasTrackerConnection; static;
    /// <summary>Verbindung aus dem Abschnitt tracker der .atlas (schreibgeschützt); Name = AName.</summary>
    class function FromTeamFile(const AName: string; const ATarget: TAtlasTrackerTarget): TAtlasTrackerConnection;
      static;
    /// <summary>Dieselbe Verbindung mit anderer Adresse; Name, Anbieter, Herkunft und die Werte für Zustand und
    /// Zuständigkeit bleiben.</summary>
    function WithUrl(const AUrl: string): TAtlasTrackerConnection;
    /// <summary>Ziel ohne Projekt und Abfrage: genug für Server, Token und Prüfung.</summary>
    function Target: TAtlasTrackerTarget;
    /// <summary>Stammt die Verbindung aus der Teamdatei (nicht änderbar)?</summary>
    function ReadOnly: Boolean;
    /// <summary>Hat der Tracker wählbare Felder und Gruppen? GitHub nicht.</summary>
    function UsesFields: Boolean;
  end;

  /// <summary>Zustand des Tokens zu einem Server.</summary>
  TAtlasTrackerTokenStatus = record
    State: TAtlasTrackerTokenState;
    /// <summary>Zeit der Prüfung (lokal); 0 = nie geprüft.</summary>
    CheckedAt: TDateTime;
    /// <summary>HTTP-Status der Prüfung; 0 ohne Antwort.</summary>
    HttpStatus: Integer;
    /// <summary>Bei der Prüfung erkannte Sprache der Oberfläche (#1263); '' unbekannt.</summary>
    Language: string;
    /// <summary>Zustand AState des Tokens, geprüft zum Zeitpunkt ACheckedAt.</summary>
    class function Create(AState: TAtlasTrackerTokenState; ACheckedAt: TDateTime;
      AHttpStatus: Integer): TAtlasTrackerTokenStatus; static;
    /// <summary>Ohne Prüfung: gespeichert oder fehlt.</summary>
    class function Stored(AHasToken: Boolean): TAtlasTrackerTokenStatus; static;
  end;

implementation

/// <summary>Adresse ohne Leerraum außen und ohne „/“ am Ende.</summary>
function NormalizedUrl(const AUrl: string): string;
begin
  Result := Trim(AUrl);
  while (Result <> '') and (Result[Length(Result)] = '/') do
  begin
    Delete(Result, Length(Result), 1);
  end;
end;

{ TAtlasTrackerConnection }

class function TAtlasTrackerConnection.Create(const AName, AProvider, AUrl: string): TAtlasTrackerConnection;
begin
  Result.Name := Trim(AName);
  Result.Provider := LowerCase(Trim(AProvider));
  Result.Url := NormalizedUrl(AUrl);
  Result.Language := '';
  Result.Source := TAtlasTrackerConnectionSource.Personal;
  Result.StateField := '';
  Result.AssigneeField := '';
  Result.StartState := '';
  Result.EndStates := nil;
  Result.EndFields := nil;
  Result.ReviewStates := nil;
  Result.GitHubStateTarget := '';
  Result.GitHubProject := '';
  Result.GitHubLinkBranch := '';
  Result.GitHubPrBase := '';
end;

class function TAtlasTrackerConnection.FromTeamFile(const AName: string;
  const ATarget: TAtlasTrackerTarget): TAtlasTrackerConnection;
begin
  Result := Create(AName, ATarget.Provider, ATarget.Url);
  Result.Source := TAtlasTrackerConnectionSource.TeamFile;
end;

function TAtlasTrackerConnection.WithUrl(const AUrl: string): TAtlasTrackerConnection;
begin
  Result := Self;
  Result.EndStates := Copy(EndStates);
  Result.EndFields := Copy(EndFields);
  Result.ReviewStates := Copy(ReviewStates);
  Result.Url := NormalizedUrl(AUrl);
end;

function TAtlasTrackerConnection.Target: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(Provider, Url, '', '');
  Result.Language := Language;
end;

function TAtlasTrackerConnection.ReadOnly: Boolean;
begin
  Result := Source = TAtlasTrackerConnectionSource.TeamFile;
end;

function TAtlasTrackerConnection.UsesFields: Boolean;
begin
  Result := not SameText(Trim(Provider), TAtlasTrackerTarget.cGitHub);
end;

{ TAtlasTrackerTokenStatus }

class function TAtlasTrackerTokenStatus.Create(AState: TAtlasTrackerTokenState; ACheckedAt: TDateTime;
  AHttpStatus: Integer): TAtlasTrackerTokenStatus;
begin
  Result.State := AState;
  Result.CheckedAt := ACheckedAt;
  Result.HttpStatus := AHttpStatus;
  Result.Language := '';
end;

class function TAtlasTrackerTokenStatus.Stored(AHasToken: Boolean): TAtlasTrackerTokenStatus;
begin
  if AHasToken then
  begin
    Result := Create(TAtlasTrackerTokenState.Saved, 0, 0);
  end
  else
  begin
    Result := Create(TAtlasTrackerTokenState.Missing, 0, 0);
  end;
end;

end.
