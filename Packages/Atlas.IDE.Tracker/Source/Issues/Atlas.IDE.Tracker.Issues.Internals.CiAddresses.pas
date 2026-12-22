/// <summary>Adressen beim Abruf vom Build-Server, ohne Netz: Weiterleitungen und wann Anmeldedaten mitgehen.</summary>
/// <remarks>
/// Adressen beim Abruf vom Build-Server (#763), ohne Netz und daher testbar:
/// wohin Atlas einer Weiterleitung folgt und wann Benutzer und Token mitgehen.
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
  System.SysUtils;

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

implementation

uses
  Atlas.Plugin.CiBuild.Contract;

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

end.
