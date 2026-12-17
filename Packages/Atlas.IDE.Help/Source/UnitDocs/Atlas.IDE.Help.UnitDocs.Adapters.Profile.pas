/// <summary>Abschnitt „Doku“ des Reiters „Atlas“ als IAtlasUnitProfileSection.</summary>
/// <remarks>
/// Abschnitt „Doku“ des Reiters „Atlas“ (#2654) als IAtlasUnitProfileSection: fragt atlas/docPage über Run (die Shell
/// reicht TAtlasIdeHost.RunRequestAsync mit dem Scope des Moduls herein: Antwort im Hauptthread, nach dem Abmelden
/// keine mehr). Ohne Server antwortet der Abschnitt sofort mit Hinweis.</remarks>
unit Atlas.IDE.Help.UnitDocs.Adapters.Profile;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.UnitProfile;

type
  /// <summary>Anfrage AMethod mit AParamsJson an den laufenden Server; ADone mit der Antwort ('' ohne). False, wenn
  /// sie nicht abging.</summary>
  TAtlasHelpDocsRun = reference to function(const AMethod, AParamsJson: string; const ADone: TProc<string>): Boolean;

  TAtlasHelpDocsProfileSection = class(TInterfacedObject, IAtlasUnitProfileSection)
  private
    FRun: TAtlasHelpDocsRun;
  public
    /// <summary>Abschnitt, der über ARun fragt; ARun = nil heißt ohne Server (sofort ein Hinweis).</summary>
    constructor Create(const ARun: TAtlasHelpDocsRun);
    /// <inheritdoc/>
    function Info: TAtlasUnitProfileSectionInfo;
    /// <inheritdoc/>
    procedure Load(const AFileName: string; const ADone: TAtlasUnitProfileDone);
    /// <inheritdoc/>
    procedure Act(const AFileName: string);
  end;

implementation

uses
  Atlas.IDE.Help.UnitDocs.Profile;

{ TAtlasHelpDocsProfileSection }

constructor TAtlasHelpDocsProfileSection.Create(const ARun: TAtlasHelpDocsRun);
begin
  inherited Create;
  FRun := ARun;
end;

function TAtlasHelpDocsProfileSection.Info: TAtlasUnitProfileSectionInfo;
begin
  Result := TAtlasUnitProfileSectionInfo.Create(TAtlasHelpDocsProfile.cSectionId, TAtlasHelpDocsProfile.cOrder);
end;

procedure TAtlasHelpDocsProfileSection.Load(const AFileName: string; const ADone: TAtlasUnitProfileDone);
begin
  if not Assigned(FRun) or not FRun(TAtlasHelpDocsProfile.cMethod, TAtlasHelpDocsProfile.Params(AFileName),
    procedure(AJson: string)
    begin
      ADone(TAtlasHelpDocsProfile.Block(AJson, AJson <> ''));
    end) then
  begin
    ADone(TAtlasHelpDocsProfile.Block('', False));
  end;
end;

procedure TAtlasHelpDocsProfileSection.Act(const AFileName: string);
begin
  // Kein Knopf.
end;

end.
