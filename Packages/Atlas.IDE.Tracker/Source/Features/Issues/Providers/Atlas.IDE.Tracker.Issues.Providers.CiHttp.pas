/// <summary>Zugänge zu Build-Servern und Trackern über HTTP, je Art der Anmeldung einer.</summary>
/// <remarks>
/// Setzt IAtlasCiTransports um (#1455): „Basic“ für Build-Server, „Bearer“ für GitHub und YouTrack, „PRIVATE-TOKEN“ für
/// GitLab CI. Regeln für https, Server, Weiterleitungen und Größengrenzen stehen beim Transport
/// (Atlas.IDE.Tracker.Issues.Internals.CiHttpTransport).</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.CiHttp;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci;

type
  /// <summary>IAtlasCiTransports über TAtlasCiHttpTransport (#1455); erzeugt nur die Komposition des Moduls
  /// Tracker.</summary>
  TAtlasCiHttpTransports = class(TInterfacedObject, IAtlasCiTransports)
  public
    /// <inheritdoc/>
    function Basic(const AServer, AUser, AToken: string): IAtlasCiTransport;
    /// <inheritdoc/>
    function Bearer(const AServer, AToken: string): IAtlasCiTransport;
    /// <inheritdoc/>
    function PrivateToken(const AServer, AToken: string): IAtlasCiTransport;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.CiAuthorization,
  Atlas.IDE.Tracker.Issues.Internals.CiHttpTransport;

{ TAtlasCiHttpTransports }

function TAtlasCiHttpTransports.Basic(const AServer, AUser, AToken: string): IAtlasCiTransport;
begin
  Result := TAtlasCiHttpTransport.Create(TAtlasCiAuthScheme.Basic, AServer, AUser, AToken);
end;

function TAtlasCiHttpTransports.Bearer(const AServer, AToken: string): IAtlasCiTransport;
begin
  Result := TAtlasCiHttpTransport.Create(TAtlasCiAuthScheme.Bearer, AServer, '', AToken);
end;

function TAtlasCiHttpTransports.PrivateToken(const AServer, AToken: string): IAtlasCiTransport;
begin
  Result := TAtlasCiHttpTransport.Create(TAtlasCiAuthScheme.PrivateToken, AServer, '', AToken);
end;

end.
