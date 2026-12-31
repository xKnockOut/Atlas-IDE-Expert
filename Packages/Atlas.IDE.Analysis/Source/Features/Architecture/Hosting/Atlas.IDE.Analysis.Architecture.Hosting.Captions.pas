/// <summary>Texte der Architekturansicht ohne Steuerelemente: Namen, Rollen, Abhängigkeiten, Zyklen, Änderungen,
/// Hinweise.</summary>
/// <remarks>
/// Texte der Architekturansicht (#1360) ohne Steuerelemente: Namen von Units und Teilsystemen, Rollen,
/// Abhängigkeiten mit Fundstelle, Zeilen im Baum der Teilsysteme, Zyklen, Änderungen des Vergleichs und Hinweise
/// der Statuszeile. Aufbau und Füllen der Listen stehen in
/// Atlas.IDE.Analysis.Architecture.Hosting.Frame.Build und …Hosting.Frame.Fill.</remarks>
unit Atlas.IDE.Analysis.Architecture.Hosting.Captions;

interface

uses
  Atlas.IDE.Analysis.Architecture.Contract;

type
  /// <summary>Texte der Architekturansicht aus dem Modell, ohne Steuerelemente.</summary>
  TAtlasArchitectureTexts = class
  public
    /// <summary>Name der Unit AUnit; '' bei ungültigem Index.</summary>
    class function UnitCaption(const AModel: TAtlasArchitectureModel; AUnit: Integer): string; static;
    /// <summary>Anzeigename der Rolle ARole (foundation, hub usw.) in der Sprache der Oberfläche; '' bei unbekannter
    /// Rolle.</summary>
    class function RoleCaption(const ARole: string): string; static;
    /// <summary>Fundstelle der Kante als „Datei:Zeile“; '' ohne Datei oder Zeile.</summary>
    class function LocationCaption(const ALink: TAtlasArchLink): string; static;
    /// <summary>Zeile einer Abhängigkeit: Quelle, Ziel, Abschnitt (interface bzw. implementation) und Fundstelle, falls
    /// bekannt.</summary>
    class function LinkCaption(const AModel: TAtlasArchitectureModel; const ALink: TAtlasArchLink): string; static;
    /// <summary>Zeile eines Teilsystems in Menü und Reiter: Name, Units, Zusammenhalt (Fundament ohne, #1365).
    /// </summary>
    class function SubsystemCaption(const AModel: TAtlasArchitectureModel; ASubsystem: Integer): string; static;
    /// <summary>Unit im Baum der Teilsysteme: Name, Grund des Ausreißers, knapp zugeordnet (#1368).</summary>
    class function MemberLine(const AModel: TAtlasArchitectureModel; AMember: Integer): string; static;
    /// <summary>Titel eines Zyklus: über interface-uses oder über implementation-uses.</summary>
    class function CycleTitle(const ACycle: TAtlasArchCycle): string; static;
    /// <summary>Angaben einer Kante im Vergleich: von → nach, Abschnitt, Grund.</summary>
    class function EdgeDetail(const AChange: TAtlasArchChange): string; static;
    /// <summary>Text einer Änderung des Vergleichs; bei neuen oder entfallenen Zyklen mit vorangestelltem
    /// Abschnitt.</summary>
    class function ChangeCaption(AKind: TAtlasArchChangeKind; const AChange: TAtlasArchChange): string; static;
    /// <summary>Zeile über dem Baum „Vergleich“: gegen welchen Stand, Fehler oder Hinweis.</summary>
    class function ComparisonInfo(const AComparison: TAtlasArchComparison): string; static;
    /// <summary>Angleichung an einen vorigen Stand (#1367) und Vergleich als Zusatz der Statuszeile.</summary>
    class function StatusNotes(const AModel: TAtlasArchitectureModel): string; static;
  end;

implementation

uses
  Atlas.IDE.Analysis.Architecture.Hosting.ModelView,
  System.SysUtils,
  Atlas.IDE.Analysis.Architecture.Hosting.Assignment,
  Atlas.IDE.Analysis.Architecture.Hosting.Texts;

{ TAtlasArchitectureTexts }

class function TAtlasArchitectureTexts.UnitCaption(const AModel: TAtlasArchitectureModel; AUnit: Integer): string;
begin
  Result := '';
  if (AUnit >= 0) and (AUnit <= High(AModel.Units)) then
  begin
    Result := AModel.Units[AUnit].Name;
  end;
end;

class function TAtlasArchitectureTexts.RoleCaption(const ARole: string): string;
begin
  Result := '';
  if ARole = 'foundation' then
  begin
    Result := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureRoleFoundation);
  end
  else if ARole = 'hub' then
  begin
    Result := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureRoleHub);
  end;
end;

class function TAtlasArchitectureTexts.LocationCaption(const ALink: TAtlasArchLink): string;
begin
  Result := '';
  if (ALink.FileName <> '') and (ALink.Line > 0) then
  begin
    Result := Format('%s:%d', [ALink.FileName, ALink.Line]);
  end;
end;

class function TAtlasArchitectureTexts.LinkCaption(const AModel: TAtlasArchitectureModel;
  const ALink: TAtlasArchLink): string;
var
  mSection, mLocation: string;
begin
  mSection := 'implementation';
  if ALink.Interface_ then
  begin
    mSection := 'interface';
  end;
  mLocation := LocationCaption(ALink);
  if mLocation <> '' then
  begin
    mSection := mSection + ', ' + mLocation;
  end;
  Result := Format('%s → %s (%s)', [UnitCaption(AModel, ALink.Source), UnitCaption(AModel, ALink.Target), mSection]);
end;

/// <summary>Zeile eines Teilsystems in Menü und Reiter: Name, Units, Zusammenhalt (Fundament ohne, #1365).</summary>
class function TAtlasArchitectureTexts.SubsystemCaption(const AModel: TAtlasArchitectureModel;
  ASubsystem: Integer): string;
var
  mSubsystem: TAtlasArchSubsystem;
begin
  mSubsystem := AModel.Subsystems[ASubsystem];
  if mSubsystem.Foundation then
  begin
    Result := TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureFoundationLine,
      [mSubsystem.Name, Length(mSubsystem.Units)]);
  end
  else
  begin
    Result := TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureSubsystemLine,
      [mSubsystem.Name, Length(mSubsystem.Units), Round(mSubsystem.Cohesion * 100)]);
  end;
end;

/// <summary>Unit im Baum der Teilsysteme: Name, Grund des Ausreißers, knapp zugeordnet (#1368).</summary>
class function TAtlasArchitectureTexts.MemberLine(const AModel: TAtlasArchitectureModel; AMember: Integer): string;
var
  mOutlier: Integer;
  mText: TAtlasArchitectureTextId;
begin
  Result := AModel.Units[AMember].Name;
  mOutlier := AModel.OutlierOf(AMember);
  if mOutlier >= 0 then
  begin
    mText := TAtlasArchitectureTextId.ArchitectureOutlierEdges;
    if AModel.Outliers[mOutlier].Reason = 'namespace' then
    begin
      mText := TAtlasArchitectureTextId.ArchitectureOutlierNamespace;
    end;
    Result := Result + ' — ' + TAtlasArchitectureStrings.Fmt(mText,
      [AModel.SubsystemName(AModel.Outliers[mOutlier].Suggested)]);
  end;
  if TAtlasArchitectureAssignment.CloseMark(AModel, AMember) <> '' then
  begin
    Result := Result + ' — ' + TAtlasArchitectureAssignment.CloseMark(AModel, AMember);
  end;
end;

class function TAtlasArchitectureTexts.CycleTitle(const ACycle: TAtlasArchCycle): string;
begin
  if ACycle.InterfaceOnly then
  begin
    Result := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureCycleInterface);
  end
  else
  begin
    Result := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureCycleImplementation);
  end;
end;

/// <summary>Angaben einer Kante im Vergleich: von → nach, Abschnitt, Grund.</summary>
class function TAtlasArchitectureTexts.EdgeDetail(const AChange: TAtlasArchChange): string;
begin
  Result := AChange.From + ' → ' + AChange.To_;
  if AChange.Section <> '' then
  begin
    Result := Result + ', ' + AChange.Section;
  end;
  if AChange.Reason = 'rare' then
  begin
    Result := Result + ', ' + TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureReasonRare);
  end
  else if AChange.Reason <> '' then
  begin
    Result := Result + ', ' + TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureReasonAgainst);
  end;
end;

class function TAtlasArchitectureTexts.ChangeCaption(AKind: TAtlasArchChangeKind;
  const AChange: TAtlasArchChange): string;
begin
  Result := AChange.Text;
  case AKind of
    TAtlasArchChangeKind.NewCycles, TAtlasArchChangeKind.RemovedCycles:
      if AChange.Section = 'interface' then
      begin
        Result := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureCycleInterface) + ': ' + Result;
      end
      else
      begin
        Result := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureCycleImplementation) +
          ': ' + Result;
      end;
    TAtlasArchChangeKind.Growth:
      Result := TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureGrowthLine,
        [AChange.Text, AChange.From, AChange.To_]);
    TAtlasArchChangeKind.Moves:
      Result := Result + ' (' + AChange.From + ' → ' + AChange.To_ + ')';
    TAtlasArchChangeKind.NewCrossLinks, TAtlasArchChangeKind.RemovedCrossLinks, TAtlasArchChangeKind.NewEdges,
    TAtlasArchChangeKind.RemovedEdges:
      Result := Result + ' (' + EdgeDetail(AChange) + ')';
    TAtlasArchChangeKind.NewUnits, TAtlasArchChangeKind.RemovedUnits: ;
  end;
end;

/// <summary>Zeile über dem Baum „Vergleich“: gegen welchen Stand, Fehler oder Hinweis.</summary>
class function TAtlasArchitectureTexts.ComparisonInfo(const AComparison: TAtlasArchComparison): string;
begin
  if AComparison.Error <> '' then
  begin
    Exit(TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureComparisonError, [AComparison.Error]));
  end;
  if not AComparison.Present then
  begin
    Exit(TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureNoComparison));
  end;
  Result := TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureComparisonInfo,
    [ExtractFileName(AComparison.Baseline), AComparison.BaselineTitle, AComparison.BaselineUnits,
    AComparison.BaselineEdges, AComparison.Count]);
  if Length(AComparison.Failed) > 0 then
  begin
    Result := Result + TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureComparisonFailed,
      [string.Join(', ', AComparison.Failed)]);
  end;
  // Verschiedene Feinheit (#1366): Teilsystemwechsel können allein daher kommen.
  if AComparison.ResolutionDiffers then
  begin
    Result := Result + TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureComparisonResolution,
      [TAtlasArchResolution.Text(AComparison.BaselineResolution, FormatSettings),
      TAtlasArchResolution.Text(AComparison.Resolution, FormatSettings)]);
  end;
end;

/// <summary>Angleichung an einen vorigen Stand (#1367) und Vergleich als Zusatz der Statuszeile.</summary>
class function TAtlasArchitectureTexts.StatusNotes(const AModel: TAtlasArchitectureModel): string;
begin
  Result := '';
  if Length(AModel.Excludes) > 0 then
  begin
    Result := TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureStatusExcludes,
      [string.Join(', ', AModel.Excludes)]);
  end;
  if AModel.AlignedSource = 'baseline' then
  begin
    Result := Result + TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureStatusAlignedBaseline,
      [AModel.AlignedText]);
  end
  else if AModel.AlignedSource <> '' then
  begin
    Result := Result + TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureStatusAlignedLast,
      [AModel.AlignedText]);
  end;
  if AModel.Comparison.Present then
  begin
    Result := Result + TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureStatusComparison,
      [AModel.Comparison.Count]);
  end
  else if AModel.Comparison.Error <> '' then
  begin
    Result := Result + ' · ' + TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureComparisonError,
      [AModel.Comparison.Error]);
  end;
end;

end.
