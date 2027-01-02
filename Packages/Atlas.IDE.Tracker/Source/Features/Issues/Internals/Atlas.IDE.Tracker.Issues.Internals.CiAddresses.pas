/// <summary>Adressen beim Abruf von Build-Server und Tracker, ohne Netz: Weiterleitungen und wann Anmeldedaten
/// mitgehen.</summary>
/// <remarks>
/// Ohne Netz und daher testbar (#763): wohin Atlas einer Weiterleitung folgt und wann Benutzer und Token mitgehen.
/// - Weiterleitung nur auf denselben Rechner; http → https ist erlaubt
///   (Jenkins hinter einem Proxy), alles andere nicht (das Token soll nie an
///   einen anderen Server gehen, z. B. an eine fremde Anmeldeseite).
/// - Artefakte (#1435): GitHub leitet auf einen Speicher anderer Rechner um.
///   Dorthin folgt Atlas nur über https; die Anmeldung geht nicht mit, weil sie
///   nur der eingetragene Server bekommt.
/// - Anmeldung nur über https und nur beim eingetragenen Server.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.CiAddresses;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract;

type
  TAtlasCiAddresses = class
  public
    /// <summary>Schema, Rechner und Port in Kleinbuchstaben; '' bei ungültiger Adresse.</summary>
    class function OriginOf(const AUrl: string): string; static;
    /// <summary>Rechner ohne Schema und Port.</summary>
    class function HostOf(const AOrigin: string): string; static;
    /// <summary>Darf Atlas von AFrom nach ATo weiterleiten (derselbe Rechner, http zu https erlaubt)?</summary>
    class function RedirectAllowed(const AFrom, ATo: string): Boolean; static;
    /// <summary>Wie RedirectAllowed, dazu jeder andere Rechner über https; nur für Artefakte.</summary>
    class function ArtifactRedirectAllowed(const AFrom, ATo: string): Boolean; static;
    /// <summary>Ziel einer Weiterleitung; relative Angaben ("/job/…") gegen AFrom, sonst unverändert.</summary>
    class function Resolve(const AFrom, ALocation: string): string; static;
    /// <summary>Benutzer und Token dürfen an AUrl gehen: https und Server gleich AServer.</summary>
    class function MayAuthenticate(const AUrl, AServer: string): Boolean; static;
  end;

  /// <summary>Weiterleitungen einer Anfrage: wohin sie gerade geht und ob sie weiter folgen darf.</summary>
  TAtlasCiRedirects = record
  public const
    /// <summary>So vielen Weiterleitungen folgt eine Anfrage höchstens.</summary>
    cMaxRedirects = 3;
  private
    /// <summary>"GET" bzw. die Methode eines Schreibens.</summary>
    FMethod: string;
    /// <summary>Ein Artefakt darf auf den Speicher eines anderen Rechners.</summary>
    FArtifact: Boolean;
    /// <summary>Schreibzugriff nur intern; siehe Url.</summary>
    FUrl: string;
    /// <summary>Zahl der Weiterleitungen bisher.</summary>
    FCount: Integer;
  public
    /// <summary>Anfrage AMethod an AUrl; AArtifact: Abruf eines Artefakts.</summary>
    class function Create(const AMethod, AUrl: string; AArtifact: Boolean): TAtlasCiRedirects; static;
    /// <summary>Der Weiterleitung nach ALocation folgen; dann ist Url das Ziel. False mit AError, wenn Atlas ihr nicht
    /// folgt: Server bei einem Schreiben, sonst Unauthorized.</summary>
    function Follow(const ALocation: string; out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Adresse, an die die Anfrage gerade geht.</summary>
    property Url: string read FUrl;
  end;

implementation

const
  cSchemeSeparator = '://';

{ TAtlasCiAddresses }

class function TAtlasCiAddresses.OriginOf(const AUrl: string): string;
begin
  Result := TAtlasCiJob.Create('', AUrl, '', False, '').Server;
end;

class function TAtlasCiAddresses.HostOf(const AOrigin: string): string;
var
  mIndex: Integer;
begin
  Result := AOrigin;
  mIndex := Pos(cSchemeSeparator, Result);
  if mIndex > 0 then
  begin
    Result := Copy(Result, mIndex + Length(cSchemeSeparator), MaxInt);
  end;
  mIndex := Pos(':', Result);
  if mIndex > 0 then
  begin
    Result := Copy(Result, 1, mIndex - 1);
  end;
end;

class function TAtlasCiAddresses.RedirectAllowed(const AFrom, ATo: string): Boolean;
var
  mFromOrigin, mToOrigin: string;
begin
  mFromOrigin := OriginOf(AFrom);
  mToOrigin := OriginOf(ATo);
  if (mFromOrigin = '') or (mToOrigin = '') then
  begin
    Exit(False);
  end;
  if mFromOrigin = mToOrigin then
  begin
    Exit(True);
  end;
  Result := mFromOrigin.StartsWith('http://') and mToOrigin.StartsWith('https://') and
    SameText(HostOf(mFromOrigin), HostOf(mToOrigin));
end;

class function TAtlasCiAddresses.ArtifactRedirectAllowed(const AFrom, ATo: string): Boolean;
begin
  Result := RedirectAllowed(AFrom, ATo) or OriginOf(ATo).StartsWith('https://');
end;

class function TAtlasCiAddresses.Resolve(const AFrom, ALocation: string): string;
begin
  Result := Trim(ALocation);
  if Result.StartsWith('/') and not Result.StartsWith('//') then
  begin
    Result := OriginOf(AFrom) + Result;
  end;
end;

class function TAtlasCiAddresses.MayAuthenticate(const AUrl, AServer: string): Boolean;
var
  mOrigin: string;
begin
  mOrigin := OriginOf(AUrl);
  Result := (mOrigin <> '') and mOrigin.StartsWith('https://') and SameText(mOrigin, AServer);
end;

{ TAtlasCiRedirects }

class function TAtlasCiRedirects.Create(const AMethod, AUrl: string; AArtifact: Boolean): TAtlasCiRedirects;
begin
  Result.FMethod := AMethod;
  Result.FArtifact := AArtifact;
  Result.FUrl := AUrl;
  Result.FCount := 0;
end;

function TAtlasCiRedirects.Follow(const ALocation: string; out AError: TAtlasCiFetchError): Boolean;
var
  mNext: string;
begin
  // Geschrieben wird nur an die eingetragene Adresse: Eine Weiterleitung ist ein Fehler, der Inhalt ginge sonst
  // an ein anderes Ziel.
  AError := TAtlasCiFetchError.Server;
  if FMethod <> 'GET' then
  begin
    Exit(False);
  end;
  Inc(FCount);
  mNext := TAtlasCiAddresses.Resolve(FUrl, ALocation);
  Result := (FCount <= cMaxRedirects) and (TAtlasCiAddresses.RedirectAllowed(FUrl, mNext) or
    (FArtifact and TAtlasCiAddresses.ArtifactRedirectAllowed(FUrl, mNext)));
  // Fremdes Ziel (z. B. Anmeldeseite eines anderen Rechners): wie eine abgelehnte Anmeldung.
  AError := TAtlasCiFetchError.Unauthorized;
  if Result then
  begin
    AError := TAtlasCiFetchError.None;
    FUrl := mNext;
  end;
end;

end.
