/// <summary>Abschnitt „Abhängigkeiten“ des Reiters „Atlas“ als IAtlasUnitProfileSection über
/// atlas.unitRelations.</summary>
/// <remarks>
/// Abschnitt „Abhängigkeiten“ des Reiters „Atlas“ (#2654) als IAtlasUnitProfileSection: fragt atlas.unitRelations mit
/// Tiefe 1 über Run (die Composition reicht TAtlasIdeHost.RunServerCommandAsync herein: Antwort im Hauptthread, nach
/// dem Abmelden des Moduls keine mehr). Läuft kein Server, antwortet der Abschnitt sofort mit Hinweis.</remarks>
unit Atlas.IDE.Analysis.UnitRelations.Adapters.Profile;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Analysis.UnitRelations.Contract;

type
  /// <summary>Serverbefehl mit Text-Antwort ('' ohne); False, wenn er nicht abging.</summary>
  TAtlasRelationsProfileRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  TAtlasRelationsProfileSection = class(TInterfacedObject, IAtlasUnitProfileSection)
  public const
    cTimeoutMs = 8000;
  private
    FRun: TAtlasRelationsProfileRun;
    FUriOf: TFunc<string, string>;
    FRules: IAtlasUnitRelationsRules;
    /// <summary>Schickt atlas.unitRelations (Tiefe 1) für AFileName; False, wenn Server, Regeln oder Dienste
    /// fehlen.</summary>
    function Send(const AFileName: string; const ADone: TAtlasUnitProfileDone): Boolean;
  public
    /// <summary>AUriOf: Datei → URI des Servers.</summary>
    constructor Create(const ARun: TAtlasRelationsProfileRun; const AUriOf: TFunc<string, string>;
      const ARules: IAtlasUnitRelationsRules);
    /// <summary>Kennung und Reihenfolge des Abschnitts.</summary>
    function Info: TAtlasUnitProfileSectionInfo;
    /// <summary>Lädt den Abschnitt für AFileName; ohne Server sofort ein Block mit Hinweis.</summary>
    procedure Load(const AFileName: string; const ADone: TAtlasUnitProfileDone);
    /// <summary>Ohne Wirkung: Der Abschnitt hat keine eigene Aktion.</summary>
    procedure Act(const AFileName: string);
  end;

implementation

uses
  Atlas.IDE.Analysis.UnitRelations.Internals.Profile;

{ TAtlasRelationsProfileSection }

constructor TAtlasRelationsProfileSection.Create(const ARun: TAtlasRelationsProfileRun;
  const AUriOf: TFunc<string, string>; const ARules: IAtlasUnitRelationsRules);
begin
  inherited Create;
  FRun := ARun;
  FUriOf := AUriOf;
  FRules := ARules;
end;

function TAtlasRelationsProfileSection.Info: TAtlasUnitProfileSectionInfo;
begin
  Result := TAtlasUnitProfileSectionInfo.Create(TAtlasUnitRelationsProfile.cSectionId,
    TAtlasUnitRelationsProfile.cOrder);
end;

function TAtlasRelationsProfileSection.Send(const AFileName: string; const ADone: TAtlasUnitProfileDone): Boolean;
var
  mRules: IAtlasUnitRelationsRules;
begin
  mRules := FRules;
  Result := Assigned(FRun) and Assigned(FUriOf) and (mRules <> nil);
  if not Result then
  begin
    Exit;
  end;
  Result := FRun(cAtlasUnitRelationsCommand, mRules.Arguments(FUriOf(AFileName), False), cTimeoutMs,
    procedure(AText: string)
    var
      mRelations: TAtlasUnitRelations;
      mAnswered: Boolean;
    begin
      mRelations := Default(TAtlasUnitRelations);
      mAnswered := (AText <> '') and mRules.Parse(AText, mRelations);
      if not mAnswered then
      begin
        mRelations := Default(TAtlasUnitRelations);
      end;
      ADone(TAtlasUnitRelationsProfile.Block(mRelations, mAnswered));
    end);
end;

procedure TAtlasRelationsProfileSection.Load(const AFileName: string; const ADone: TAtlasUnitProfileDone);
begin
  if not Send(AFileName, ADone) then
  begin
    ADone(TAtlasUnitRelationsProfile.Block(Default(TAtlasUnitRelations), False));
  end;
end;

procedure TAtlasRelationsProfileSection.Act(const AFileName: string);
begin
  // Kein Knopf.
end;

end.
