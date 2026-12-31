/// <summary>Regel undefined-conditional: unbekanntes bedingtes Symbol.</summary>
/// <remarks>
/// Unbekannte bedingte Symbole (undefined-conditional, #572): {$IFDEF DEBGU} ist für den Compiler kein Fehler, der
/// Zweig ist einfach nie aktiv. Die Regel meldet jede Abfrage ({$IFDEF}, {$IFNDEF}, Defined(…) in {$IF} und
/// {$ELSEIF}), deren Symbol in keiner Quelle vorkommt, aus der der Compiler es nimmt:
///   - Vorgabe des Compilers für irgendeine Plattform oder Version (MSWINDOWS, WIN64, VER370 …),
///   - DCC_Define der .dproj in irgendeiner Konfiguration oder Plattform des Projekts (nur in Release gesetzt genügt),
///   - {$DEFINE} in der Datei oder in ihren Include-Dateien,
///   - conditionals.external (Symbole, die der Build von außen setzt).
/// Die Meldung schlägt das ähnlichste bekannte Symbol vor („meinten Sie DEBUG?“); die Korrektur ersetzt es.
/// Still ohne Projekt (Projektgruppe unbekannt, keine lesbare .dproj) und in Dateien mit {$I}-Dateien, die sich nicht
/// lesen lassen: Was sie definieren, ist unbekannt. Die Übersicht über alle Symbole eines Projekts liefert der Befehl
/// atlas.server.conditionalSymbols (Lsp.Adapters.ConditionalOverview).
/// </remarks>
unit Rules.Internals.Builtin.UndefinedConditional;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cUndefinedConditionalRuleId = 'undefined-conditional';

type
  TUndefinedConditionalRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet undefined-conditional in ARegistry an.</summary>
procedure RegisterUndefinedConditionalRules(ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.ConditionalScanner,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.IncludeFiles,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Projects.ConditionalSymbols,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TUndefinedConditionalText = (Title, Unknown, Suggestion, Fix);

const
  cTexts: array[TUndefinedConditionalText] of TAtlasText = (
    (De: 'Unbekanntes bedingtes Symbol'; En: 'Unknown conditional symbol'),
    (De: '%s ist weder vom Compiler noch in den Projektoptionen noch mit {$DEFINE} gesetzt; die Abfrage hat immer ' +
      'dasselbe Ergebnis.';
     En: '%s is set neither by the compiler nor in the project options nor with {$DEFINE}; the test always has the ' +
      'same result.'),
    (De: ' Meinten Sie %s?'; En: ' Did you mean %s?'),
    (De: '%s durch %s ersetzen'; En: 'Replace %s with %s'));

{$SCOPEDENUMS OFF}

/// <summary>Anwendbar: Es gibt Dateien zu lesen, eine Projektgruppe, einen Dateinamen und Bedingungen im Text.
/// </summary>
function CanCheck(const AContext: TRuleContext): Boolean;
begin
  Result := Assigned(AContext.ReadFile) and (AContext.ProjectFiles <> nil) and (AContext.FileName <> '') and
    TPascalPreprocessor.HasConditionals(AContext.Text);
end;

/// <summary>Symbole der Projektoptionen aller Projekte, zu denen die Datei gehört; False ohne lesbare .dproj.
/// </summary>
function LoadProject(const AContext: TRuleContext; out ASymbols: TProjectSymbols): Boolean;
var
  mProject: TGroupProject;
  mFileName, mText: string;
  mRead: TProjectSymbols;
begin
  ASymbols := Default(TProjectSymbols);
  Result := False;
  for mProject in AContext.ProjectFiles.ProjectsOf(AContext.FileName, False) do
  begin
    mFileName := ChangeFileExt(mProject.FileName, '.dproj');
    if not AContext.ProjectFiles.ReadText(mFileName, mText) then
    begin
      Continue;
    end;
    try
      mRead := TProjectConditionals.Read(mFileName, mText);
    except
      on EProjectError do
      begin
        Continue;
      end;
    end;
    ASymbols.Symbols := ASymbols.Symbols + mRead.Symbols;
    ASymbols.SearchPaths := ASymbols.SearchPaths + mRead.SearchPaths;
    Result := True;
  end;
end;

/// <summary>Sucht {$I}-Dateien wie der Compiler über Ordner der Datei und Suchpfade, gelesen über den Kontext.
/// </summary>
function ContextResolver(const AContext: TRuleContext; const ASearchPaths: TArray<string>): TIncludeResolver;
var
  mRead: TRuleFileReader;
  mExists: TRuleFileExists;
begin
  mRead := AContext.ReadFile;
  mExists := AContext.FileExists;
  Result := TIncludeFiles.Resolver(ASearchPaths,
    function(const AFileName: string): Boolean
    var
      mBytes: TBytes;
    begin
      if Assigned(mExists) then
      begin
        Result := mExists(AFileName);
      end
      else
      begin
        Result := mRead(AFileName, mBytes);
      end;
    end,
    function(const AFileName: string; out AText: string): Boolean
    var
      mBytes: TBytes;
      mFormat: TFileFormat;
    begin
      Result := mRead(AFileName, mBytes);
      if Result then
      begin
        AText := TFileEncoding.Decode(mBytes, mFormat);
      end;
    end);
end;

procedure ReportSite(const AReport: IRuleReport; const ASite: TConditionalSite; const AKnown: TConditionalKnown);
var
  mMessage, mSuggestion: string;
  mFixes: TArray<TRuleFix>;
begin
  mMessage := cTexts[TUndefinedConditionalText.Unknown].Fmt([ASite.Written]);
  mSuggestion := AKnown.Suggestion(ASite.Name);
  mFixes := nil;
  if mSuggestion <> '' then
  begin
    mMessage := mMessage + cTexts[TUndefinedConditionalText.Suggestion].Fmt([mSuggestion]);
    mFixes := [TRuleFix.Create(cTexts[TUndefinedConditionalText.Fix].Fmt([ASite.Written, mSuggestion]),
      [TTextEdit.Create(ASite.Range, mSuggestion)])];
  end;
  AReport.Add(ASite.Range, mMessage, TRuleConfidence.High, mFixes);
end;

{ TUndefinedConditionalRule }

function TUndefinedConditionalRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cUndefinedConditionalRuleId, TRuleSeverity.Warning,
    cTexts[TUndefinedConditionalText.Title].Text);
end;

procedure TUndefinedConditionalRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mProject: TProjectSymbols;
  mScan: TConditionalScan;
  mKnown: TConditionalKnown;
  mSite: TConditionalSite;
begin
  if not CanCheck(AContext) or not LoadProject(AContext, mProject) then
  begin
    Exit;
  end;
  mScan := TConditionalScanner.Scan(AContext.Text, AContext.FileName,
    ContextResolver(AContext, mProject.SearchPaths));
  if Length(mScan.Missing) > 0 then
  begin
    Exit;
  end;
  mKnown := TConditionalKnown.Create(mProject, mScan, AContext.ExternalConditionals);
  try
    for mSite in mScan.Sites do
    begin
      if (mSite.Kind = TConditionalSiteKind.Query) and not mSite.Included and not mKnown.IsKnown(mSite.Name) then
      begin
        ReportSite(AReport, mSite, mKnown);
      end;
    end;
  finally
    mKnown.Free;
  end;
end;

procedure RegisterUndefinedConditionalRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TUndefinedConditionalRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.UndefinedConditional', cTexts);

end.
