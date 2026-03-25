var { useState, useEffect, useCallback, useMemo } = React;

var GRAPHQL_URL = (typeof window !== 'undefined' && window.__NEXT_DATA__ && window.__NEXT_DATA__.runtimeConfig && window.__NEXT_DATA__.runtimeConfig.NEXT_PUBLIC_GRAPHQL_ENDPOINT) || 'http://localhost:4010/graphql';

function ExecutionDashboard() {
  var [isChatOpen, setIsChatOpen] = useState(false);
  var [topAccounts, setTopAccounts] = useState(null);
  var [atRiskContracts, setAtRiskContracts] = useState(null);
  var [isLoading, setIsLoading] = useState(true);

  var chatContext = useMemo(function() {
    return 'You are the Sales Agent for Jeri, an aftermarket sales representative. Jeri manages accounts in the Americas region with quarterly targets: PSA $100K, L&M $100K, total $200K (50/50 product-service mix). Key focus: increasing L&M sales, converting equipment-only accounts to PSA contracts, and upselling connected services. Use the si_trajectory semantic layer to query customer accounts, service contracts, equipment installed base, and revenue data. Help identify next-best-actions, expiring contracts to renew, and cross-sell opportunities. Always provide specific account names and dollar amounts.';
  }, []);

  var chatPrompts = ['Summarize the top 10 next contracts to sell', 'How are we trending compared to last quarter?', 'Which accounts have expiring PSA contracts?', 'Top cross-sell opportunities for connected services'];

  var fetchTopAccounts = useCallback(function() {
    setIsLoading(true);
    var sql = "SELECT cm.customer_name, cm.account_tier, cm.building_type, SUM(srt.revenue) as total_revenue, COUNT(DISTINCT sc.contract_id) as contracts FROM trajectory.customer_master cm LEFT JOIN trajectory.service_revenue_by_type srt ON cm.cust_id = srt.cust_id AND srt.year = 2025 LEFT JOIN trajectory.service_contracts sc ON cm.cust_id = sc.cust_id WHERE cm.region = 'Americas' AND cm.continued_business = 'Continued Business' GROUP BY cm.customer_name, cm.account_tier, cm.building_type ORDER BY total_revenue DESC LIMIT 10";
    var query = '{ si_trajectory { executeSQL(query: "' + sql.replace(/"/g, '\\"') + '") { success rows } } }';

    fetch(GRAPHQL_URL, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ query: query }) })
    .then(function(r) { return r.json(); })
    .then(function(result) {
      if (result.data && result.data.si_trajectory) { setTopAccounts(JSON.parse(result.data.si_trajectory.executeSQL.rows || '[]')); }
      setIsLoading(false);
    })
    .catch(function() { setIsLoading(false); });
  }, [GRAPHQL_URL]);

  var fetchAtRisk = useCallback(function() {
    var sql = "SELECT cm.customer_name, sc.contract_type, sc.annual_value, sc.end_date, sc.renewal_probability FROM trajectory.service_contracts sc JOIN trajectory.customer_master cm ON sc.cust_id = cm.cust_id WHERE sc.status IN ('Renewal Due', 'At-Risk') ORDER BY sc.annual_value DESC";
    var query = '{ si_trajectory { executeSQL(query: "' + sql.replace(/"/g, '\\"') + '") { success rows } } }';

    fetch(GRAPHQL_URL, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ query: query }) })
    .then(function(r) { return r.json(); })
    .then(function(result) {
      if (result.data && result.data.si_trajectory) { setAtRiskContracts(JSON.parse(result.data.si_trajectory.executeSQL.rows || '[]')); }
    })
    .catch(function() {});
  }, [GRAPHQL_URL]);

  useEffect(function() { fetchTopAccounts(); fetchAtRisk(); }, []);

  var serviceGoals = [
    { initiative: 'L&M — Increase L&M sales', current: '$50,000', remaining: '$85,000', target: '$135,000' },
    { initiative: 'PSA — Increase service contract penetration', current: '$70,000', remaining: '$51,000', target: '$121,000' }
  ];

  return (
    <div className="p-6">
      <div className="flex items-center justify-between mb-6">
        <h1 className="text-2xl font-bold text-gray-900">Welcome, Jeri</h1>
        <button onClick={function(){setIsChatOpen(true);}} className="flex items-center gap-2 px-4 py-2.5 rounded-lg bg-purple-600 text-white text-sm font-semibold hover:bg-purple-700">
          <Sparkles size={16}/> Ask Sales Agent
        </button>
      </div>

      <Card className="p-6 mb-6">
        <div className="flex items-center justify-between mb-4">
          <div className="flex items-center gap-3">
            <h2 className="text-lg font-bold text-gray-900">Aftermarket service goals</h2>
            <span className="px-2.5 py-0.5 rounded-full text-[10px] font-semibold bg-purple-50 text-purple-700 border border-purple-200">Prioritization from Helen</span>
          </div>
        </div>
        <div className="flex items-center gap-8 mb-5 pb-4 border-b border-gray-100">
          <div className="text-center"><p className="text-sm text-gray-500">PSA</p><p className="text-2xl font-bold">$100,000</p></div>
          <div className="text-center"><p className="text-sm text-gray-500">L&M</p><p className="text-2xl font-bold">$100,000</p></div>
          <div className="text-center"><p className="text-sm text-gray-500">Total</p><p className="text-2xl font-bold">$200,000</p></div>
          <span className="text-[10px] bg-gray-100 px-2 py-0.5 rounded">50/50 product-service mix</span>
        </div>
        <DataTable
          columns={[
            { header: 'Initiative', accessor: 'initiative' },
            { header: 'Current', accessor: 'current', align: 'right' },
            { header: 'Remaining', accessor: 'remaining', align: 'right' },
            { header: 'Target', accessor: 'target', align: 'right' }
          ]}
          data={serviceGoals}
        />
      </Card>

      {topAccounts && topAccounts.length > 0 && (
        <Card className="p-6 mb-6">
          <h2 className="text-lg font-bold text-gray-900 mb-4">Top Americas Accounts (Live Data)</h2>
          <DataTable
            columns={[
              { header: 'Account', accessor: 'customer_name' },
              { header: 'Tier', accessor: 'account_tier' },
              { header: 'Building Type', accessor: 'building_type' },
              { header: 'Revenue', accessor: 'total_revenue', align: 'right', format: function(v) { return v ? '$' + Number(v).toLocaleString() : '-'; } },
              { header: 'Contracts', accessor: 'contracts', align: 'right' }
            ]}
            data={topAccounts}
          />
        </Card>
      )}

      {atRiskContracts && atRiskContracts.length > 0 && (
        <Card className="p-6 mb-6">
          <h2 className="text-lg font-bold text-gray-900 mb-4">Contracts Requiring Attention (Live Data)</h2>
          <DataTable
            columns={[
              { header: 'Account', accessor: 'customer_name' },
              { header: 'Type', accessor: 'contract_type' },
              { header: 'Annual Value', accessor: 'annual_value', align: 'right', format: function(v) { return '$' + Number(v).toLocaleString(); } },
              { header: 'End Date', accessor: 'end_date' },
              { header: 'Renewal Prob.', accessor: 'renewal_probability', align: 'right', format: function(v) { return (Number(v) * 100).toFixed(0) + '%'; } }
            ]}
            data={atRiskContracts}
          />
        </Card>
      )}

      {isLoading && <div className="text-center py-8"><p className="text-sm text-gray-500">Loading live data from Vera Hub...</p></div>}

      <BaseModal isOpen={isChatOpen} onClose={function(){setIsChatOpen(false);}} zIndex={200}>
        <BaseModalContent className="w-full max-w-2xl flex flex-col overflow-hidden" onClick={function(e){e.stopPropagation();}}>
          <div className="overflow-hidden p-5 flex flex-col" style={{height:'80vh'}}>
            <div className="flex-1 min-h-0">
              <VeraChat title="Sales Agent" welcomeMessage="Hello Jeri! I can help analyze your accounts, identify next-best-actions, and find contracts to close. I have access to customer data, service contracts, and equipment information." placeholder="Ask about your accounts..." examplePrompts={chatPrompts} agentId="knowledge:graph-explorer" systemPrompt={chatContext} />
            </div>
          </div>
        </BaseModalContent>
      </BaseModal>
    </div>
  );
}

render(<ExecutionDashboard />);
