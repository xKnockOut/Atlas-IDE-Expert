/// <summary>Setzt eine Seite von atlas/docPage ohne VCL als Doku für die rechte Seite des Fensters
/// „Atlas-Doku“.</summary>
/// <remarks>
/// Rechte Seite des Fensters „Atlas-Doku“ (#2430) ohne VCL: setzt aus einer Seite von atlas/docPage eine Doku, die
/// der Doku-Satz wie im Hover zeigt (TAtlasDocView). Vorn die Signatur als Delphi-Code und die Beschreibung; dann die
/// Abschnitte der XMLDoc; darunter als Tabellen Vorfahren, Interfaces, Nachfahren, Typen, Routinen, Mitglieder und
/// Überladungen. Namen sind Verweise (Lauf Ref): Location.Name ist der Pfad der Seite ("TTyp.Mitglied"),
/// Location.UnitName die Unit; das Fenster wählt damit den Knoten im Baum.</remarks>
unit Atlas.IDE.Help.DocBrowser.Hosting.Sheet;

interface

uses
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Help.DocBrowser.Contract;

type
  TAtlasDocSheet = class
  public
    /// <summary>Doku für APage.</summary>
    class function Compose(const APage: TAtlasDocPage): TAtlasDoc; static;
    /// <summary>Signatur für die Ordnung der Parameter; Unit-Seiten haben keine.</summary>
    class function Signature(const APage: TAtlasDocPage): TAtlasDocSignature; static;
    /// <summary>Ziel eines Verweises auf die Seite APath der Unit AUnitName mit Fundort AFileName:ALine (1-basiert).
    /// </summary>
    class function Target(const AUnitName, APath, AFileName: string; ALine: Integer): TAtlasDocTarget; static;
  end;

implementation

uses
  Atlas.Plugin.Documentation.Signature,
  System.SysUtils,
  Atlas.IDE.Help.DocBrowser.Hosting.Texts;

function Run(AKind: TAtlasDocRunKind; const AText: string): TAtlasDocRun;
begin
  Result := TAtlasDocRun.Create(AKind, AText);
end;

function Muted(const AText: string): TAtlasDocRun;
begin
  Result := TAtlasDocRun.Create(TAtlasDocRunKind.Text, AText);
  Result.Italic := True;
end;

function RefRun(const AText: string; const ATarget: TAtlasDocTarget): TAtlasDocRun;
begin
  Result := TAtlasDocRun.Create(TAtlasDocRunKind.Ref, AText, ATarget.Name);
  Result.Location := ATarget;
end;

procedure Append(var ARuns: TAtlasDocRuns; const ARun: TAtlasDocRun);
begin
  SetLength(ARuns, Length(ARuns) + 1);
  ARuns[High(ARuns)] := ARun;
end;

procedure AddSection(var ASections: TArray<TAtlasDocSection>; const ASection: TAtlasDocSection);
begin
  SetLength(ASections, Length(ASections) + 1);
  ASections[High(ASections)] := ASection;
end;

function Row(const AHeading, AName: string; const ARuns: TAtlasDocRuns): TAtlasDocSection;
begin
  Result := Default(TAtlasDocSection);
  Result.Kind := TAtlasDocSectionKind.UnitContents;
  Result.Heading := AHeading;
  Result.Name := AName;
  Result.Runs := ARuns;
end;

/// <summary>Beschreibung hinter dem Namen: Kurzdoku oder „nicht dokumentiert“.</summary>
procedure AddSummary(var ARuns: TAtlasDocRuns; const ASummary: string);
begin
  if ASummary <> '' then
  begin
    Append(ARuns, Run(TAtlasDocRunKind.Text, ' – ' + ASummary));
  end
  else
  begin
    Append(ARuns, Muted(' – ' + TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.Undocumented)));
  end;
end;

procedure AddItems(var ASections: TArray<TAtlasDocSection>; AHeading: TAtlasDocBrowserTextId;
  const AItems: TArray<TAtlasDocItem>; const AUnitName, APrefix, AFileName: string);
var
  mItem: TAtlasDocItem;
  mRuns: TAtlasDocRuns;
  mHeading: string;
begin
  if Length(AItems) = 0 then
  begin
    Exit;
  end;
  mHeading := Format('%s (%d)', [TAtlasDocBrowserStrings.Text(AHeading), Length(AItems)]);
  for mItem in AItems do
  begin
    mRuns := nil;
    Append(mRuns, RefRun(mItem.Name, TAtlasDocSheet.Target(AUnitName, APrefix + mItem.Name, AFileName,
      mItem.Line)));
    AddSummary(mRuns, mItem.Summary);
    AddSection(ASections, Row(mHeading, mItem.Kind, mRuns));
  end;
end;

procedure AddOverloads(var ASections: TArray<TAtlasDocSection>; const AItems: TArray<TAtlasDocItem>);
var
  mItem: TAtlasDocItem;
  mRuns: TAtlasDocRuns;
  mHeading: string;
begin
  // Eine Überladung allein ist die Seite selbst.
  if Length(AItems) < 2 then
  begin
    Exit;
  end;
  mHeading := Format('%s (%d)', [TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.HeadingOverloads),
    Length(AItems)]);
  for mItem in AItems do
  begin
    mRuns := nil;
    Append(mRuns, Run(TAtlasDocRunKind.Code, mItem.Signature));
    AddSummary(mRuns, mItem.Summary);
    AddSection(ASections, Row(mHeading, IntToStr(mItem.Line), mRuns));
  end;
end;

procedure AddLocations(var ASections: TArray<TAtlasDocSection>; AHeading: TAtlasDocBrowserTextId;
  const ALocations: TArray<TAtlasDocLocation>);
var
  mLocation: TAtlasDocLocation;
  mRuns: TAtlasDocRuns;
  mHeading: string;
begin
  if Length(ALocations) = 0 then
  begin
    Exit;
  end;
  mHeading := Format('%s (%d)', [TAtlasDocBrowserStrings.Text(AHeading), Length(ALocations)]);
  for mLocation in ALocations do
  begin
    mRuns := nil;
    Append(mRuns, RefRun(mLocation.Name, TAtlasDocSheet.Target(mLocation.UnitName, mLocation.Name,
      mLocation.FileName, mLocation.Line)));
    AddSection(ASections, Row(mHeading, mLocation.UnitName, mRuns));
  end;
end;

/// <summary>Beschreibung: Signatur, Kurzdoku bzw. „nicht dokumentiert“, Herkunft geerbter Doku.</summary>
function Head(const APage: TAtlasDocPage): TAtlasDocSection;
var
  mSection: TAtlasDocSection;
  mRun: TAtlasDocRun;
  mSignature: string;
  mHasSummary: Boolean;
begin
  Result := Default(TAtlasDocSection);
  Result.Kind := TAtlasDocSectionKind.Summary;
  mSignature := APage.Signature;
  if APage.IsUnit then
  begin
    mSignature := 'unit ' + APage.Name + ';';
  end;
  if mSignature <> '' then
  begin
    Append(Result.Runs, Run(TAtlasDocRunKind.CodeBlock, mSignature));
  end;
  mHasSummary := False;
  for mSection in APage.Doc.SectionsOf(TAtlasDocSectionKind.Summary) do
  begin
    if mHasSummary then
    begin
      Append(Result.Runs, Run(TAtlasDocRunKind.Paragraph, ''));
    end;
    for mRun in mSection.Runs do
    begin
      Append(Result.Runs, mRun);
    end;
    mHasSummary := True;
  end;
  if not mHasSummary then
  begin
    Append(Result.Runs, Muted(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.Undocumented)));
  end;
  if APage.InheritedFrom <> '' then
  begin
    Append(Result.Runs, Run(TAtlasDocRunKind.Paragraph, ''));
    Append(Result.Runs, Muted(TAtlasDocBrowserStrings.Fmt(TAtlasDocBrowserTextId.InheritedFrom,
      [APage.InheritedFrom])));
  end;
end;

{ TAtlasDocSheet }

class function TAtlasDocSheet.Target(const AUnitName, APath, AFileName: string; ALine: Integer): TAtlasDocTarget;
begin
  Result := Default(TAtlasDocTarget);
  Result.Name := APath;
  Result.UnitName := AUnitName;
  Result.FileName := AFileName;
  Result.Line := ALine - 1;
  if Result.Line < 0 then
  begin
    Result.Line := 0;
  end;
end;

class function TAtlasDocSheet.Compose(const APage: TAtlasDocPage): TAtlasDoc;
var
  mSection: TAtlasDocSection;
  mPrefix: string;
begin
  Result := Default(TAtlasDoc);
  Result.Origin := APage.Doc.Origin;
  AddSection(Result.Sections, Head(APage));
  for mSection in APage.Doc.Sections do
  begin
    if mSection.Kind <> TAtlasDocSectionKind.Summary then
    begin
      AddSection(Result.Sections, mSection);
    end;
  end;
  AddLocations(Result.Sections, TAtlasDocBrowserTextId.HeadingAncestors, APage.Ancestors);
  AddLocations(Result.Sections, TAtlasDocBrowserTextId.HeadingInterfaces, APage.Interfaces);
  AddLocations(Result.Sections, TAtlasDocBrowserTextId.HeadingDescendants, APage.Descendants);
  AddItems(Result.Sections, TAtlasDocBrowserTextId.HeadingTypes, APage.Types, APage.UnitName, '', APage.FileName);
  AddItems(Result.Sections, TAtlasDocBrowserTextId.HeadingRoutines, APage.Routines, APage.UnitName, '',
    APage.FileName);
  mPrefix := APage.Address.Path + '.';
  AddItems(Result.Sections, TAtlasDocBrowserTextId.HeadingMembers, APage.Members, APage.UnitName, mPrefix,
    APage.FileName);
  AddOverloads(Result.Sections, APage.Overloads);
end;

class function TAtlasDocSheet.Signature(const APage: TAtlasDocPage): TAtlasDocSignature;
begin
  Result := Default(TAtlasDocSignature);
  if not APage.IsUnit and (APage.Signature <> '') then
  begin
    Result := TAtlasDocSignatures.Parse(APage.Signature);
  end;
end;

end.
