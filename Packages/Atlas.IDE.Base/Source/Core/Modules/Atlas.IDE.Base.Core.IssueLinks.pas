/// <summary>Zugang der Module zu den Issue-Adressen des Trackers; ohne Tracker leer.</summary>
/// <remarks>
/// Issue-Links in Begründungen (#1123), Vertrag in Atlas.IDE.Base.Foundation.IssueLinks. Gefragt wird die Registry bei
/// jedem Aufruf: Der Tracker darf jederzeit kommen und gehen (Regel 2), und eine noch gezeigte Doku hält nichts von ihm
/// fest (Regel 3). Hauptthread.</remarks>
unit Atlas.IDE.Base.Core.IssueLinks;

interface

uses
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Issue-Adressen des angemeldeten Trackers.</summary>
  TAtlasIssueLinks = class
  public
    /// <summary>Adresse zu AKey vom ersten laufenden Modul aus ARegistry; '' ohne.</summary>
    class function Url(const ARegistry: IAtlasModuleRegistry; const AKey: string): string; static;
    /// <summary>Url über die Registry von Base, für TAtlasDocContent.IssueUrl.</summary>
    class function Resolver: TAtlasDocIssueUrl; static;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.IssueLinks,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry;

{ TAtlasIssueLinks }

class function TAtlasIssueLinks.Url(const ARegistry: IAtlasModuleRegistry; const AKey: string): string;
var
  mLinks: IAtlasIssueLinks;
begin
  Result := '';
  if TAtlasModuleContributions.First(ARegistry, IAtlasIssueLinks, mLinks) then
  begin
    Result := mLinks.Url(AKey);
  end;
end;

class function TAtlasIssueLinks.Resolver: TAtlasDocIssueUrl;
begin
  Result :=
    function(const AKey: string): string
    begin
      Result := Url(AtlasModuleRegistry, AKey);
    end;
end;

end.
