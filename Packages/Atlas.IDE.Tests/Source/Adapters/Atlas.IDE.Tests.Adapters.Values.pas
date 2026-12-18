/// <summary>Erwartet und erhalten eines Fehlschlags für Base und die Willkommensseite (IAtlasTestValues).</summary>
/// <remarks>
/// Erwartet und erhalten eines Fehlschlags für Base und die Willkommensseite (#1779): TAtlasTestsValues erfüllt
/// IAtlasTestValues (Atlas.IDE.Base.Foundation.Tests) für „Vergleichen“ im Befund-Hover und auf der Kachel
/// „Testergebnisse“. Den Vergleich des letzten Laufs reicht die Shell (Atlas.IDE.Tests.Shell.Results) als
/// Methodenreferenzen in TAtlasTestsValuesHooks herein; der Adapter kennt keine Unit des Features.</remarks>
unit Atlas.IDE.Tests.Adapters.Values;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Tests;

type
  /// <summary>Werte an einer Zeile bzw. eines Tests.</summary>
  TAtlasTestsHasValuesAtFunc = reference to function(ALine: Integer): Boolean;
  TAtlasTestsLineProc = reference to procedure(ALine: Integer);
  TAtlasTestsHasValuesFunc = reference to function(const AFullName: string): Boolean;
  TAtlasTestsNameProc = reference to procedure(const AFullName: string);

  /// <summary>Was „Vergleichen“ aus der Shell braucht; jede Referenz ist gesetzt.</summary>
  TAtlasTestsValuesHooks = record
    HasValuesAt: TAtlasTestsHasValuesAtFunc;
    CompareAt: TAtlasTestsLineProc;
    HasValues: TAtlasTestsHasValuesFunc;
    Compare: TAtlasTestsNameProc;
  end;

  TAtlasTestsValues = class(TInterfacedObject, IAtlasTestValues)
  private
    FHooks: TAtlasTestsValuesHooks;
  public
    /// <summary>Adapter mit den Haken AHooks anlegen, über die er den Vergleich des letzten Laufs erreicht.</summary>
    constructor Create(const AHooks: TAtlasTestsValuesHooks);
    /// <inheritdoc/>
    function HasValuesAt(ALine: Integer): Boolean;
    /// <inheritdoc/>
    procedure CompareAt(ALine: Integer);
    /// <inheritdoc/>
    function HasValues(const AFullName: string): Boolean;
    /// <inheritdoc/>
    procedure Compare(const AFullName: string);
  end;

implementation

{ TAtlasTestsValues }

constructor TAtlasTestsValues.Create(const AHooks: TAtlasTestsValuesHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

function TAtlasTestsValues.HasValuesAt(ALine: Integer): Boolean;
begin
  Result := FHooks.HasValuesAt(ALine);
end;

procedure TAtlasTestsValues.CompareAt(ALine: Integer);
begin
  FHooks.CompareAt(ALine);
end;

function TAtlasTestsValues.HasValues(const AFullName: string): Boolean;
begin
  Result := FHooks.HasValues(AFullName);
end;

procedure TAtlasTestsValues.Compare(const AFullName: string);
begin
  FHooks.Compare(AFullName);
end;

end.
