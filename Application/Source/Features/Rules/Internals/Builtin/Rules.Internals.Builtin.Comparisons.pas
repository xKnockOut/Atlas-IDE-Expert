/// <summary>Vergleichsoperatoren als Text: Seiten tauschen und Vergleich verneinen.</summary>
/// <remarks>
/// Die Vergleichsoperatoren (=, &lt;>, &lt;, &lt;=, >, >=) als Text, für Regeln, die einen Vergleich umformen: die
/// Seiten
/// tauschen (0 &lt; X wird X > 0) und den Vergleich verneinen (nicht A &lt; B ist A >= B).
/// </remarks>
unit Rules.Internals.Builtin.Comparisons;

interface

/// <summary>Der Vergleich mit vertauschten Seiten: aus A &lt; B wird B &gt; A; = und &lt;&gt; bleiben.</summary>
function MirroredComparison(const AOperator: string): string;

/// <summary>Der Vergleich, der genau dann gilt, wenn AOperator nicht gilt: aus = wird &lt;&gt;, aus &lt; wird &gt;=.</summary>
function NegatedComparison(const AOperator: string): string;

implementation

function MirroredComparison(const AOperator: string): string;
begin
  Result := AOperator;
  if AOperator = '<' then
  begin
    Result := '>';
  end
  else if AOperator = '>' then
  begin
    Result := '<';
  end
  else if AOperator = '<=' then
  begin
    Result := '>=';
  end
  else if AOperator = '>=' then
  begin
    Result := '<=';
  end;
end;

function NegatedComparison(const AOperator: string): string;
begin
  Result := AOperator;
  if AOperator = '=' then
  begin
    Result := '<>';
  end
  else if AOperator = '<>' then
  begin
    Result := '=';
  end
  else if AOperator = '<' then
  begin
    Result := '>=';
  end
  else if AOperator = '>=' then
  begin
    Result := '<';
  end
  else if AOperator = '<=' then
  begin
    Result := '>';
  end
  else if AOperator = '>' then
  begin
    Result := '<=';
  end;
end;

end.
